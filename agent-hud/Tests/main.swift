// Unit tests for the pure logic behind the HUD.
//
// Named main.swift because swiftc only allows top-level code there; it is the
// test entry point and never ships in the app bundle.
//
// Compiled together with Sources/*.swift (minus main.swift) by `test.sh`, so
// the tests see the same code the app ships. No XCTest: the app has no Xcode
// project, and a plain runner keeps `swiftc` as the only requirement.

import Foundation

// MARK: - Tiny harness

private var failures = 0
private var checks = 0

private func check(_ condition: Bool, _ message: String) {
    checks += 1
    if !condition {
        failures += 1
        print("  FAIL  \(message)")
    }
}

private func checkEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String) {
    checks += 1
    if actual != expected {
        failures += 1
        print("  FAIL  \(message)\n          expected: \(expected)\n          actual:   \(actual)")
    }
}

private func section(_ name: String) {
    print("- \(name)")
}

// MARK: - Fixtures

private func rawAgent(
    _ paneId: String,
    kind: String = "pi",
    status: String = "idle",
    cwd: String? = nil,
    title: String? = nil,
    workspaceId: String? = nil,
    seq: Int = 0
) -> RawAgent {
    RawAgent(
        paneId: paneId,
        kind: kind,
        status: status,
        cwd: cwd,
        title: title,
        sessionId: nil,
        workspaceId: workspaceId,
        stateChangeSeq: seq,
        revision: 1
    )
}

private func snapshot(_ agents: [RawAgent], workspaces: [String: String] = [:]) -> Snapshot {
    Snapshot(version: "0.9.5", protocolVersion: 22, agents: agents, workspaces: workspaces, tabs: [:])
}

private func board(
    _ agents: [RawAgent],
    workspaces: [String: String] = [:],
    activity: [String: Date] = [:]
) -> Board {
    BoardBuilder.build(
        config: .default,
        local: snapshot(agents, workspaces: workspaces),
        localError: nil,
        remote: [:],
        activity: activity,
        now: Date(timeIntervalSince1970: 0)
    )
}

private func agentRow(
    _ paneId: String,
    name: String? = nil,
    status: String = "idle",
    workspace: String? = nil,
    seq: Int = 0
) -> AgentRow {
    AgentRow(
        id: paneId,
        name: name ?? paneId,
        kind: "pi",
        status: status,
        machine: nil,
        paneId: paneId,
        cwd: nil,
        sessionId: nil,
        workspace: workspace,
        activitySeq: seq,
        lastActiveAt: nil
    )
}

// MARK: - Agent naming

section("agent naming")
do {
    let b = board([
        rawAgent("w5:p1", cwd: "/Users/me/gongchenhao", title: "π - litellm额度 - gongchenhao"),
    ])
    checkEqual(b.rows.first?.name, "litellm额度", "pi session name drops the glyph and the trailing directory")

    let b2 = board([
        rawAgent("w7:p3", cwd: "/Users/me/carher-runtime", title: "π - runtime flow - regression - carher-runtime"),
    ])
    checkEqual(b2.rows.first?.name, "runtime flow - regression", "a session name containing separators keeps them")

    let b3 = board([
        rawAgent("w7:p1", cwd: "/Users/me/carher-runtime", title: "π - carher-runtime"),
    ])
    // Note: `piSessionName` returns "" here and `displayName` falls back to the
    // directory, so the name is the directory either way. This documents the
    // user-visible result rather than guarding one branch.
    checkEqual(b3.rows.first?.name, "carher-runtime", "an unnamed pi session shows the directory")

    let b4 = board([
        rawAgent("w1:p1", cwd: "/tmp/x", title: "custom title"),
    ])
    checkEqual(b4.rows.first?.name, "custom title", "a title that is not a pi session string is kept as is")

    let b5 = board([
        rawAgent("w1:p1", cwd: "/tmp/x", title: nil),
        rawAgent("w1:p2", cwd: "/tmp/x", title: nil),
    ])
    checkEqual(
        b5.rows.map(\.name).sorted(),
        ["x · w1:p1", "x · w1:p2"],
        "duplicate names are disambiguated with the pane id"
    )
}

// MARK: - Counts and ordering

section("counts and ordering")
do {
    let b = board([
        rawAgent("w1:p1", status: "idle", seq: 10),
        rawAgent("w1:p2", status: "working", seq: 20),
        rawAgent("w1:p3", status: "blocked", seq: 30),
        rawAgent("w1:p4", status: "done", seq: 40),
        rawAgent("w1:p5", status: "unknown", seq: 50),
    ])
    checkEqual(b.counts.total, 5, "total counts every row")
    checkEqual(b.counts.blocked, 1, "blocked count")
    checkEqual(b.counts.working, 1, "working count")
    checkEqual(b.counts.idle, 1, "idle count")
    checkEqual(b.counts.done, 1, "done count")
    checkEqual(b.counts.other, 2, "other holds done and unknown")
    checkEqual(b.rows.first(where: { $0.status == "blocked" })?.isActive, true, "blocked counts as active")
    checkEqual(b.rows.first(where: { $0.status == "working" })?.isActive, true, "working counts as active")
    checkEqual(b.rows.first(where: { $0.status == "idle" })?.isActive, false, "idle is not active")
    checkEqual(b.rows.first(where: { $0.status == "done" })?.isActive, false, "done is not active")
}

section("status ranking")
do {
    // Equal activity: the sequence cannot break the tie, so status ranks.
    let b = board([
        rawAgent("w1:p1", status: "idle"),
        rawAgent("w1:p2", status: "working"),
        rawAgent("w1:p3", status: "blocked"),
        rawAgent("w1:p4", status: "done"),
        rawAgent("w1:p5", status: "unknown"),
    ])
    checkEqual(
        b.rows.map(\.status),
        ["blocked", "working", "idle", "done", "unknown"],
        "with equal recency rows sort blocked, working, idle, then the rest"
    )
}

section("recency")
do {
    // No observed activity: Herdr's sequence decides, newest first.
    let b = board([
        rawAgent("w1:p1", status: "idle", seq: 100),
        rawAgent("w1:p2", status: "idle", seq: 300),
        rawAgent("w1:p3", status: "idle", seq: 200),
    ])
    checkEqual(b.rows.map(\.paneId), ["w1:p2", "w1:p3", "w1:p1"], "equal status falls back to the herdr sequence")
}

do {
    // Observed activity outranks the sequence: the HUD has seen w1:p1 change
    // more recently even though w1:p2 has the higher Herdr sequence.
    let b = board(
        [
            rawAgent("w1:p1", status: "idle", seq: 100),
            rawAgent("w1:p2", status: "idle", seq: 300),
        ],
        activity: ["w1:p1": Date(timeIntervalSince1970: 900)]
    )
    checkEqual(b.rows.map(\.paneId), ["w1:p1", "w1:p2"], "observed activity outranks the herdr sequence")
    checkEqual(b.rows.first?.lastActiveAt, Date(timeIntervalSince1970: 900), "the activity timestamp is carried onto the row")
}

// MARK: - Workspace resolution

section("workspace resolution")
do {
    let b = board(
        [
            rawAgent("w1:p1", workspaceId: "w1"),
            rawAgent("w2:p1", workspaceId: "w2"),
            rawAgent("w9:p1", workspaceId: nil),
            rawAgent("w9:p2", workspaceId: "missing"),
        ],
        workspaces: ["w1": "alpha", "w2": "beta"]
    )
    checkEqual(
        b.rows.map(\.workspace),
        ["alpha", "beta", nil, nil],
        "known workspace ids resolve to labels; unknown or absent ids stay nil"
    )
}

// MARK: - Grouping

section("grouping")
do {
    checkEqual(WorkspaceGrouping.groups(from: []).count, 0, "no rows gives no groups")

    let onlyFallback = WorkspaceGrouping.groups(from: [agentRow("p1"), agentRow("p2")])
    checkEqual(onlyFallback.map(\.workspace), ["其他"], "rows without a workspace form one fallback group")
    checkEqual(onlyFallback.first?.rows.count, 2, "the fallback group keeps both rows")
}

do {
    // The fallback row is the most recent, so a naive first-seen grouping would
    // put it first.
    let rows = [
        agentRow("p9", status: "idle", workspace: nil, seq: 900),
        agentRow("p1", workspace: "alpha", seq: 500),
        agentRow("p2", workspace: "beta", seq: 100),
    ]
    let groups = WorkspaceGrouping.groups(from: rows)
    checkEqual(groups.map(\.workspace), ["alpha", "beta", "其他"], "the fallback group always sorts last")
    checkEqual(groups.last?.rows.map(\.paneId), ["p9"], "the fallback group keeps its rows")
}

do {
    // Within-group order must match the incoming board order.
    let rows = [
        agentRow("a1", workspace: "alpha", seq: 300),
        agentRow("b1", workspace: "beta", seq: 200),
        agentRow("a2", workspace: "alpha", seq: 100),
        agentRow("a3", workspace: "alpha", seq: 50),
    ]
    let groups = WorkspaceGrouping.groups(from: rows)
    checkEqual(groups.map(\.workspace), ["alpha", "beta"], "groups keep first-seen order")
    checkEqual(groups.first?.rows.map(\.paneId) ?? [], ["a1", "a2", "a3"], "within-group order is preserved")
    checkEqual(groups.dropFirst().first?.rows.map(\.paneId) ?? [], ["b1"], "each group gets only its own rows")

    let totalRows = groups.reduce(0) { $0 + $1.rows.count }
    checkEqual(totalRows, rows.count, "grouping never drops a row")
}

do {
    let rows = [agentRow("p1", workspace: "alpha", seq: 10), agentRow("p2", workspace: nil, seq: 20)]
    checkEqual(
        WorkspaceGrouping.groups(from: rows).map(\.workspace),
        ["alpha", "其他"],
        "a fallback that is already last keeps its place"
    )
}

do {
    // Two agents without a workspace plus one workspace: the fallback must not
    // be duplicated or reordered away.
    let rows = [
        agentRow("p9", workspace: nil, seq: 30),
        agentRow("p1", workspace: "alpha", seq: 20),
        agentRow("p8", workspace: nil, seq: 10),
    ]
    let groups = WorkspaceGrouping.groups(from: rows)
    checkEqual(groups.map(\.workspace), ["alpha", "其他"], "fallback stays a single group, last")
    checkEqual(groups.dropFirst().first?.rows.map(\.paneId) ?? [], ["p9", "p8"], "fallback rows keep board order")
}

section("remote machines")
do {
    var channel = RemoteState()
    channel.snapshot = snapshot([rawAgent("wr:p1", status: "working")])
    let b = BoardBuilder.build(
        config: .default,
        local: snapshot([rawAgent("w1:p1", status: "idle")]),
        localError: nil,
        remote: ["symbol-150-jms": channel],
        now: Date(timeIntervalSince1970: 0)
    )
    checkEqual(
        b.rows.map(\.id).sorted(),
        ["symbol-150-jms::wr:p1", "w1:p1"],
        "remote rows keep the machine prefix in their id"
    )
    checkEqual(b.counts.remote, 1, "remote count")
    checkEqual(b.counts.total, 2, "total includes remote rows")
    checkEqual(b.rows.first(where: { $0.isRemote })?.machine, "symbol-150-jms", "remote rows carry their machine label")
}

do {
    // Same status and activity, so the machine check decides. The remote pane
    // id is chosen so the *name* tie-breaker would put it first: if the
    // local-before-remote rule were removed, this assertion would fail.
    var channel = RemoteState()
    channel.snapshot = snapshot([rawAgent("w0:p1", status: "idle")])
    let b = BoardBuilder.build(
        config: .default,
        local: snapshot([rawAgent("w1:p1", status: "idle")]),
        localError: nil,
        // Only machines listed in the config contribute rows.
        remote: ["symbol-150-jms": channel],
        now: Date(timeIntervalSince1970: 0)
    )
    checkEqual(
        b.rows.map(\.id),
        ["w1:p1", "symbol-150-jms::w0:p1"],
        "local rows sort ahead of remote rows on a tie"
    )
}

section("kind ordering")
do {
    // Equal status, activity and sequence: the kind order breaks the tie.
    let b = board([
        rawAgent("w1:p1", kind: "pi"),
        rawAgent("w1:p2", kind: "claude"),
        rawAgent("w1:p3", kind: "codex"),
        rawAgent("w1:p4", kind: "opencode"),
        rawAgent("w1:p5", kind: "other-agent"),
    ])
    checkEqual(
        b.rows.map(\.kind),
        ["claude", "opencode", "codex", "pi", "other-agent"],
        "kinds sort claude, opencode, codex, pi, then anything else"
    )
}

section("status summary")
do {
    var counts = Counts()
    checkEqual(
        StatusSummary.visible(in: counts).map(\.rawValue),
        ["working"],
        "an empty board still shows the running count (at zero)"
    )

    counts.working = 2
    checkEqual(
        StatusSummary.visible(in: counts).map(\.rawValue),
        ["working"],
        "a running count does not pull in the empty statuses"
    )

    counts.blocked = 1
    counts.done = 3
    counts.idle = 12
    checkEqual(
        StatusSummary.visible(in: counts).map(\.rawValue),
        ["blocked", "working", "done", "idle"],
        "all four appear, in blocked, working, done, idle order"
    )

    counts.blocked = 0
    checkEqual(
        StatusSummary.visible(in: counts).map(\.rawValue),
        ["working", "done", "idle"],
        "a cleared status drops out again"
    )

    // Distinct values, so swapping any two mappings fails.
    var distinct = Counts()
    distinct.blocked = 1
    distinct.working = 2
    distinct.done = 3
    distinct.idle = 4
    for (status, expected) in [(StatusCount.blocked, 1), (.working, 2), (.done, 3), (.idle, 4)] {
        checkEqual(status.value(in: distinct), expected, "\(status.rawValue) reads its own count")
    }

    checkEqual(StatusCount.blocked.value(in: counts), 0, "a zeroed status reads zero")
}

section("settings registry")
do {
    // Keys must be unique: a collision would silently share storage between
    // two unrelated settings.
    let keys = [
        HUDSettings.Key.layout,
        HUDSettings.Key.collapsed,
        HUDSettings.Key.sideSize,
        HUDSettings.Key.textScale,
        HUDSettings.Key.settingsPane,
        HUDSettings.Key.recentLimit,
        HUDSettings.Key.collapsedWorkspaces,
        HUDSettings.Key.squadCollapsed,
        HUDSettings.Key.notifyCompletions,
        HUDSettings.Key.notificationSound,
        HUDSettings.Key.activity,
    ]
    checkEqual(Set(keys).count, keys.count, "every settings key is distinct")
    check(keys.allSatisfy { $0.hasPrefix("AgentHUD.") }, "keys stay in the app's namespace")

    // The keys already shipped, so renaming one would drop a user's setting.
    checkEqual(HUDSettings.Key.textScale, "AgentHUD.textScale", "textScale keeps its shipped key")
    checkEqual(HUDSettings.Key.notificationSound, "AgentHUD.notificationSound", "sound keeps its shipped key")
    checkEqual(HUDSettings.Key.sideSize, "AgentHUD.sideSize.v1", "sideSize keeps its shipped key")

    checkEqual(HUDSettings.originKey(for: .vertical), "AgentHUD.origin.v2.vertical", "vertical origin key")
    checkEqual(HUDSettings.originKey(for: .horizontal), "AgentHUD.origin.v2.horizontal", "horizontal origin key")
    checkEqual(
        Set([HUDSettings.originKey(for: .vertical), HUDSettings.originKey(for: .horizontal)]).count,
        2,
        "each layout gets its own origin key"
    )
}

section("recent limit")
do {
    // An unset Int key reads as 0, which is not a usable limit.
    checkEqual(HUDSettings.RecentLimit.resolve(stored: 0), 10, "an unset limit falls back to the default")
    checkEqual(HUDSettings.RecentLimit.resolve(stored: -5), 10, "a negative limit falls back too")
    checkEqual(HUDSettings.RecentLimit.resolve(stored: 7), 7, "a value in range is kept")
    checkEqual(HUDSettings.RecentLimit.resolve(stored: 1), 3, "below the range clamps up")
    checkEqual(HUDSettings.RecentLimit.resolve(stored: 9999), 50, "above the range clamps down")
    checkEqual(HUDSettings.RecentLimit.clamp(3), 3, "the lower bound is inclusive")
    checkEqual(HUDSettings.RecentLimit.clamp(50), 50, "the upper bound is inclusive")
    check(
        HUDSettings.RecentLimit.range.contains(HUDSettings.RecentLimit.defaultValue),
        "the default sits inside the range"
    )
}

section("side size bounds")
do {
    checkEqual(HUDSettings.SideSize.clampWidth(100), 140, "width clamps up to the minimum")
    checkEqual(HUDSettings.SideSize.clampWidth(900), 520, "width clamps down to the maximum")
    checkEqual(HUDSettings.SideSize.clampWidth(300), 300, "a width in range is kept")
    checkEqual(HUDSettings.SideSize.clampHeight(100, limit: 900), 200, "height clamps up to the minimum")
    checkEqual(HUDSettings.SideSize.clampHeight(5000, limit: 900), 900, "height clamps to the screen limit")
    // A tiny screen must not produce a height below the minimum.
    checkEqual(HUDSettings.SideSize.clampHeight(150, limit: 50), 200, "a limit under the minimum still yields the minimum")
}

section("text scale")
do {
    checkEqual(HUDTextScale.clamp(0.1), 0.85, "scale clamps up")
    checkEqual(HUDTextScale.clamp(9), 1.6, "scale clamps down")
    checkEqual(HUDTextScale.clamp(1.15), 1.15, "the default is unchanged by clamping")
    check(HUDTextScale.range.contains(HUDTextScale.defaultScale), "the default scale sits inside the range")
}

section("settings panes")
do {
    let panes = SettingsPane.allCases
    checkEqual(panes.map(\.rawValue), ["appearance", "display", "notifications"], "panes are in sidebar order")
    checkEqual(Set(panes.map(\.id)).count, panes.count, "pane ids are unique, so ForEach cannot collide")
    check(panes.allSatisfy { !$0.title.isEmpty }, "every pane has a title")
    check(panes.allSatisfy { !$0.subtitle.isEmpty }, "every pane has a subtitle for the header")
    check(panes.allSatisfy { !$0.symbol.isEmpty }, "every pane has a sidebar icon")
    checkEqual(Set(panes.map(\.title)).count, panes.count, "titles are distinct")
    // A pane added without a case in the window's switch would not compile,
    // but one added without a title would silently render an empty row.
    checkEqual(SettingsPane.appearance.title, "外观", "appearance title")
    checkEqual(SettingsPane.display.title, "显示", "display title")
    checkEqual(SettingsPane.notifications.title, "通知", "notifications title")

    // The open pane is persisted as a raw string; an unknown or empty value
    // must fall back rather than leave the window blank.
    checkEqual(SettingsPane(rawValue: "display"), .display, "a stored pane round-trips")
    checkEqual(SettingsPane(rawValue: "nope"), nil, "an unknown pane is rejected so the view can fall back")
    checkEqual(SettingsPane(rawValue: ""), nil, "an unset pane is rejected too")
    check(
        HUDSettings.Key.settingsPane != HUDSettings.Key.textScale,
        "the pane key does not collide with another setting"
    )
}

section("squad configuration")
do {
    // No squad block at all keeps the built-in squad.
    checkEqual(HUDConfig.squadSpec(from: nil), nil, "an absent squad block keeps the built-in squad")

    // A block without `members` is not an opt-out either.
    var nameOnly = HUDConfig.SquadFile()
    nameOnly.name = "只有名字"
    checkEqual(HUDConfig.squadSpec(from: nameOnly), nil, "a squad block without members keeps the built-in squad")

    // An explicit empty list turns the feature off.
    var empty = HUDConfig.SquadFile()
    empty.members = []
    checkEqual(HUDConfig.squadSpec(from: empty)?.members.count, 0, "an explicit empty list yields no members")
    checkEqual(HUDConfig.squadSpec(from: empty)?.isEmpty, true, "an empty spec reports isEmpty")

    // A member without a session id cannot be matched, so it is dropped.
    var noID = HUDConfig.SquadFile()
    noID.members = [HUDConfig.SquadFile.MemberFile(sessionId: nil, name: "x", role: "y", lead: true)]
    checkEqual(HUDConfig.squadSpec(from: noID)?.members.count, 0, "a member without a session id is dropped")

    var blankID = HUDConfig.SquadFile()
    blankID.members = [HUDConfig.SquadFile.MemberFile(sessionId: "   ", name: "x", role: nil, lead: nil)]
    checkEqual(HUDConfig.squadSpec(from: blankID)?.members.count, 0, "a whitespace session id is dropped too")

    // Only the id is required; the rest falls back.
    var minimal = HUDConfig.SquadFile()
    minimal.members = [HUDConfig.SquadFile.MemberFile(sessionId: "abc", name: nil, role: nil, lead: nil)]
    let resolved = HUDConfig.squadSpec(from: minimal)
    checkEqual(resolved?.name, SquadDefinition.builtInName, "an unnamed squad uses the built-in name")
    checkEqual(resolved?.members.first?.sessionId, "abc", "the session id is kept")
    checkEqual(resolved?.members.first?.name, "abc", "an unnamed member falls back to its id")
    checkEqual(resolved?.members.first?.role, "", "a missing role is empty, not a placeholder")
    checkEqual(resolved?.members.first?.lead, false, "lead defaults to false")

    // A full definition round-trips, and whitespace is trimmed.
    var full = HUDConfig.SquadFile()
    full.name = "  我的编队  "
    full.members = [
        HUDConfig.SquadFile.MemberFile(sessionId: " id-1 ", name: " 甲 ", role: " 负责人 ", lead: true),
        HUDConfig.SquadFile.MemberFile(sessionId: "id-2", name: "乙", role: "成员", lead: false),
    ]
    let spec = HUDConfig.squadSpec(from: full)
    checkEqual(spec?.name, "我的编队", "the squad name is trimmed")
    checkEqual(spec?.members.count, 2, "both members survive")
    checkEqual(spec?.members.first?.sessionId, "id-1", "the session id is trimmed")
    checkEqual(spec?.members.first?.name, "甲", "the member name is trimmed")
    checkEqual(spec?.members.first?.lead, true, "lead is honoured")
    checkEqual(spec?.members.last?.lead, false, "non-lead members stay non-lead")

    // The built-in squad is still well formed.
    check(!SquadDefinition.builtIn.isEmpty, "the built-in squad has members")
    checkEqual(SquadDefinition.builtIn.members.filter(\.lead).count, 1, "the built-in squad has exactly one lead")
    checkEqual(
        Set(SquadDefinition.builtIn.members.map(\.sessionId)).count,
        SquadDefinition.builtIn.members.count,
        "built-in session ids are unique"
    )
}

section("squad visibility")
do {
    // An empty spec produces no squad at all, so the panel shows no section.
    SquadDefinition.configure(with: SquadSpec(name: "x", members: []))
    checkEqual(SquadBuilder.build(rows: [], registry: [:]).count, 0, "an empty squad yields no section")

    // A configured squad whose members are all absent is equally useless.
    let absent = SquadSpec(
        name: "x",
        members: [SquadMemberDefinition(sessionId: "nobody", name: "n", role: "r", lead: true)]
    )
    SquadDefinition.configure(with: absent)
    checkEqual(
        SquadBuilder.build(rows: [], registry: [:]).count,
        0,
        "a squad with nobody running yields no section"
    )

    // One present member is enough to show it.
    let row = AgentRow(
        id: "w1:p1",
        name: "live",
        kind: "claude",
        status: "working",
        machine: nil,
        paneId: "w1:p1",
        cwd: nil,
        sessionId: "nobody",
        workspace: nil,
        activitySeq: 1,
        lastActiveAt: nil
    )
    let shown = SquadBuilder.build(rows: [row], registry: [:])
    checkEqual(shown.count, 1, "a present member brings the section back")
    checkEqual(shown.first?.name, "x", "the configured squad name is used")
    checkEqual(shown.first?.members.first?.status, "working", "the live status is read from the row")
    checkEqual(shown.first?.presentCount, 1, "present count")

    SquadDefinition.configure(with: nil)
    check(!SquadDefinition.current.isEmpty, "clearing the override restores the built-in squad")
}

// MARK: - Layout modes

section("layout")
do {
    checkEqual(HUDLayout(rawValue: "vertical"), .vertical, "vertical parses")
    checkEqual(HUDLayout(rawValue: "horizontal"), .horizontal, "horizontal parses")
    checkEqual(HUDLayout(rawValue: "diagonal"), nil, "an unknown layout is rejected")
}

// MARK: - Squad completion notifications

section("squad")
do {
    checkEqual(SquadDefinition.members.count, 5, "the squad has five members")
    checkEqual(
        SquadDefinition.members.filter { $0.lead }.map { $0.name },
        ["brain design"],
        "brain design is the only lead"
    )
    checkEqual(
        Set(SquadDefinition.members.map { $0.sessionId }).count,
        SquadDefinition.members.count,
        "session ids are unique"
    )
    checkEqual(SquadDefinition.members[1].role, "Brain 侧设计", "brian flow owns the brain side")

    check(SquadTransition.isCompletion(previous: "working", current: "idle"), "working -> idle completes")
    check(SquadTransition.isCompletion(previous: "working", current: "done"), "working -> done completes")
    check(SquadTransition.isCompletion(previous: "busy", current: "idle"), "registry busy -> idle completes")
    check(!SquadTransition.isCompletion(previous: nil, current: "idle"), "first snapshot never notifies")
    check(!SquadTransition.isCompletion(previous: "idle", current: "idle"), "staying idle does not notify")
    check(
        !SquadTransition.isCompletion(previous: "blocked", current: "idle"),
        "clearing a prompt is not a completed turn"
    )
    check(!SquadTransition.isCompletion(previous: "idle", current: "working"), "starting work does not notify")
    checkEqual(SquadTransition.normalize("busy"), "working", "registry busy normalizes to working")
    checkEqual(SquadTransition.normalize("done"), "done", "done stays done")
}

// MARK: - Completion sounds

section("sounds")
do {
    checkEqual(NotificationSound.allCases.count, 9, "nine completion sounds ship")
    checkEqual(
        Set(NotificationSound.allCases.map { $0.title }).count,
        NotificationSound.allCases.count,
        "sound titles are unique"
    )
    checkEqual(NotificationSound(rawValue: "magpie-chirp"), .magpieChirp, "the chirp round-trips")
}

// MARK: - Squad status

section("squad status")
do {
    let ids = SquadDefinition.members.map { $0.sessionId }
    let rows = [
        AgentRow(id: "w2:pY", name: "brian flow", kind: "claude", status: "working",
                 machine: nil, paneId: "w2:pY", cwd: "/tmp/her-brain", sessionId: ids[1],
                 workspace: "w2", activitySeq: 3, lastActiveAt: Date(timeIntervalSince1970: 1_000)),
        AgentRow(id: "w2:pJ", name: "agent hub dev", kind: "claude", status: "idle",
                 machine: nil, paneId: "w2:pJ", cwd: "/tmp/autolink-nexus", sessionId: ids[2],
                 workspace: "w2", activitySeq: 2, lastActiveAt: Date(timeIntervalSince1970: 900)),
        AgentRow(id: "wJ:p1", name: "nexus dev", kind: "claude", status: "done",
                 machine: nil, paneId: "wJ:p1", cwd: "/tmp/carher-runtime", sessionId: ids[3],
                 workspace: "wJ", activitySeq: 1, lastActiveAt: Date(timeIntervalSince1970: 800)),
        AgentRow(id: "w2:pG", name: "kelly", kind: "claude", status: "idle",
                 machine: nil, paneId: "w2:pG", cwd: "/tmp/brain", sessionId: ids[4],
                 workspace: "w2", activitySeq: 4, lastActiveAt: Date(timeIntervalSince1970: 1_050)),
    ]
    let registry = [
        ids[0]: ClaudeSessionInfo(
            sessionId: ids[0], name: "brain design", status: "busy",
            updatedAt: Date(timeIntervalSince1970: 1_100)
        ),
    ]
    let squads = SquadBuilder.build(rows: rows, registry: registry)
    checkEqual(squads.count, 1, "one squad is built")
    checkEqual(squads[0].presentCount, 5, "all five members resolve")
    let lead = squads[0].members.first { $0.isLead }
    checkEqual(lead?.sessionId, ids[0], "brain design is the lead")
    checkEqual(lead?.status, "working", "registry busy maps to working")
    check(lead?.paneId == nil, "the background lead has no Herdr pane")
    let nexus = squads[0].members.first { $0.sessionId == ids[3] }
    checkEqual(nexus?.status, "done", "a Herdr row status is used as-is")
    check(nexus?.paneId == "wJ:p1", "pane id is kept for click-to-jump")

    let partial = SquadBuilder.build(rows: rows, registry: [:])
    let missingLead = partial[0].members.first { $0.isLead }
    checkEqual(missingLead?.present, false, "an absent lead is marked missing")
    checkEqual(missingLead?.status, "missing", "absent member status is missing")
}

// MARK: - Typography

section("typography")
do {
    checkEqual(HUDTextScale.clamp(0.5), 0.85, "small values clamp to the minimum")
    checkEqual(HUDTextScale.clamp(2.0), 1.6, "large values clamp to the maximum")
    checkEqual(HUDTextScale.clamp(1.0), 1.0, "in-range values pass through")
}

// MARK: - Usage formatting

section("usage")
do {
    checkEqual(ClaudeUsageFormat.tokens(999), "999", "small token counts stay raw")
    checkEqual(ClaudeUsageFormat.tokens(375_328), "375.3k", "kilotokens keep one decimal")
    checkEqual(ClaudeUsageFormat.tokens(1_048_576), "1M", "a 1M window drops the decimal")
    checkEqual(ClaudeUsageFormat.tokens(297_470), "297.5k", "context matches Claude's 297.5k")
    checkEqual(ClaudeUsageFormat.tokens(500_000), "500k", "round numbers drop the .0")
    checkEqual(ClaudeUsageFormat.percent(297_470, 500_000), "59%", "percent is rounded")
    checkEqual(ClaudeUsageFormat.percent(758_155, 800_000), "95%", "high percent is correct")
    checkEqual(ClaudeUsageFormat.rate(38.4), "38", "rates are whole numbers")
}

// MARK: - Usage formatting

section("usage")
do {
    checkEqual(ClaudeUsageFormat.modelName("claude-opus-5-5"), "Opus 5.5", "opus 5.5 is shortened")
    checkEqual(ClaudeUsageFormat.modelName("claude-opus-5"), "Opus 5", "opus 5 is shortened")
    checkEqual(ClaudeUsageFormat.modelName("claude-sonnet-5"), "Sonnet 5", "sonnet 5 is shortened")
    checkEqual(ClaudeUsageFormat.modelName(nil), nil, "missing model stays nil")
}

// MARK: - Context limits

section("context limits")
do {
    var settings = ClaudeContextWindow.Settings()
    settings.autoCompactWindows["claude-opus-5-5"] = 500_000
    settings.autoCompactWindows["claude-opus-5"] = 800_000
    settings.maxContext = 1_048_576
    checkEqual(ClaudeContextWindow.effectiveLimit(model: "claude-opus-5-5", settings: settings), 500_000, "autocompact window wins over the model max")
    checkEqual(ClaudeContextWindow.effectiveLimit(model: "claude-opus-5", settings: settings), 800_000, "per-model window is respected")
    checkEqual(ClaudeContextWindow.effectiveLimit(model: "unknown-model", settings: settings), 1_048_576, "fallback is the configured max")
    var empty = ClaudeContextWindow.Settings()
    checkEqual(ClaudeContextWindow.effectiveLimit(model: "claude-opus-5", settings: empty), 1_000_000, "model default without settings")
}

// MARK: - Usage parsers

section("usage parsers")
do {
    let contextBlock = """
    ## Context Usage

    **Model:** claude-opus-5
    **Tokens:** 62.5k / 600k (10%)
    """
    let parsed = ClaudeUsageParser.contextUsage(in: contextBlock)
    checkEqual(parsed?.tokens, 62_500, "context tokens are parsed")
    checkEqual(parsed?.limit, 600_000, "context window is parsed")
    checkEqual(parsed?.model, "claude-opus-5", "context model is parsed")
    checkEqual(
        ClaudeUsageParser.autoCompactWindow(in: "Auto-compact window for Opus 5 set to 600k tokens"),
        600_000,
        "/autocompact output is parsed"
    )
    checkEqual(
        ClaudeUsageParser.autoCompactWindow(in: "Auto-compact window for Opus 5 unchanged: 1m tokens"),
        1_000_000,
        "/autocompact unchanged output is parsed"
    )
}

// MARK: - Result

print("")
if failures == 0 {
    print("HUDCoreTests: all \(checks) assertions passed")
    exit(0)
} else {
    print("HUDCoreTests: \(failures) of \(checks) assertions FAILED")
    exit(1)
}
