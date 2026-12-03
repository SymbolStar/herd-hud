import SwiftUI
import AppKit

// MARK: - Palette

enum HUDTheme {
    static let working = Color(red: 0.30, green: 0.86, blue: 0.55)
    static let blocked = Color(red: 1.00, green: 0.73, blue: 0.32)
    static let idle = Color.white.opacity(0.35)
    static let done = Color(red: 0.47, green: 0.64, blue: 1.00)
    static let unknown = Color.white.opacity(0.28)
    static let claude = Color(red: 0.64, green: 0.56, blue: 0.99)
    static let opencode = Color(red: 0.36, green: 0.83, blue: 0.62)
    static let codex = Color(red: 1.00, green: 0.74, blue: 0.38)
    static let pi = Color(red: 0.40, green: 0.72, blue: 1.00)

    static func status(_ value: String) -> Color {
        switch value {
        case "working": return working
        case "blocked": return blocked
        case "done": return done
        case "unknown": return unknown
        default: return idle
        }
    }

    static func kind(_ value: String) -> Color {
        switch value {
        case "claude": return claude
        case "opencode": return opencode
        case "codex": return codex
        case "pi": return pi
        default: return unknown
        }
    }
}

// MARK: - Root panel

struct PanelView: View {
    @ObservedObject var store: AgentStore
    /// Configured column width; a user-dragged size overrides it.
    let configuredWidth: CGFloat
    @AppStorage(HUDSettings.Key.textScale) private var textScale: Double = HUDTextScale.defaultScale
    @AppStorage(HUDSettings.Key.recentLimit) private var storedRecentLimit: Int = HUDSettings.RecentLimit.defaultValue
    @State private var showAll = false
    @State private var horizontalAll = false
    /// Workspace labels the user has folded; persisted in UserDefaults.
    @State private var squadCollapsed: Bool = UserDefaults.standard.bool(forKey: HUDSettings.Key.squadCollapsed)
    @State private var collapsedWorkspaces: Set<String> = {
        let saved = UserDefaults.standard.stringArray(forKey: HUDSettings.Key.collapsedWorkspaces) ?? []
        return Set(saved)
    }()

    private var board: Board? { store.board }

    private var width: CGFloat { store.sideSize?.width ?? configuredWidth }

    private var compact: Bool { width < 220 }

    /// The board rows are already ordered by most recent activity; show the
    /// most recent `recentLimit` unless the user asks for everything.
    private var recentLimit: Int { HUDSettings.RecentLimit.resolve(stored: storedRecentLimit) }

    private var rows: [AgentRow] {
        guard let board else { return [] }
        if showAll { return board.rows }
        return Array(board.rows.prefix(recentLimit))
    }

    private var horizontalRows: [AgentRow] {
        guard let board else { return [] }
        if horizontalAll { return board.rows }
        return Array(board.rows.prefix(recentLimit))
    }

    /// Width of the folded side tab; the controller sizes the window to match.
    static let collapsedWidth: CGFloat = 34
    static let collapsedHeight: CGFloat = 150

    private var isCollapsedTab: Bool { store.layoutMode == .vertical && store.collapsed }

    var body: some View {
        Group {
            if isCollapsedTab {
                collapsedBody
                    .frame(width: Self.collapsedWidth)
                    .frame(maxHeight: .infinity)
            } else if store.layoutMode == .vertical {
                verticalBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                horizontalBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .background(
            VisualEffectView()
                .overlay(Color.black.opacity(0.18))
        )
        .clipShape(RoundedRectangle(cornerRadius: isCollapsedTab ? 10 : 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: isCollapsedTab ? 10 : 14, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 0.5)
        )
        .environment(\.colorScheme, .dark)
        .environment(\.hudTextScale, CGFloat(textScale))
    }

    // MARK: vertical (right edge)

    private var verticalBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            divider
            verticalContent
            divider
            verticalFooter
        }
    }

    private var header: some View {
        HStack(spacing: compact ? 4 : 8) {
            // The wordmark yields to the counts: in the compact column the four
            // status pills plus the two buttons leave no room for it.
            if !compact {
                Text("AGENTS")
                    .hudFont(size: 10, weight: .bold)
                    .tracking(1.6)
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer(minLength: 2)
            countsInline
            // Four counts plus this button need roughly 140 pt of header at the
            // widest (three-digit counts, capped at 99+). Below that the counts
            // win and the switch stays in the menu bar ("布局：顶部横向 / 右侧竖列").
            if !compact || width >= 165 {
                layoutButton
            }
            collapseButton
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 8 : 10)
    }

    private var collapseButton: some View {
        Button {
            store.setCollapsed(true)
        } label: {
            Image(systemName: "chevron.right")
                .hudFont(size: 9, weight: .bold)
                .foregroundStyle(Color.white.opacity(0.4))
                .frame(width: 14, height: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("折叠到屏幕边")
    }

    // MARK: collapsed side tab

    /// A slim tab that keeps the live counts visible; click anywhere to unfold.
    /// Each count is a coloured disc with the number inside; `StatusSummary`
    /// decides which ones appear (running always, the rest when non-zero).
    private var collapsedBody: some View {
        VStack(spacing: 7) {
            Image(systemName: "chevron.left")
                .hudFont(size: 9, weight: .bold)
                .foregroundStyle(Color.white.opacity(0.45))
            if let board {
                ForEach(Self.statusBadges(board.counts)) { badge in
                    countDisc(badge.value, color: badge.color)
                }
                if !board.herdrAvailable {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .hudFont(size: 9)
                        .foregroundStyle(HUDTheme.blocked)
                }
            } else {
                ProgressView().controlSize(.mini)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { store.setCollapsed(false) }
        .help(collapsedHelp)
    }

    private struct CountBadge: Identifiable {
        let label: String
        let value: Int
        let color: Color
        var id: String { label }
    }

    /// The counts to show, in `StatusSummary`'s order, with their colours.
    private static func statusBadges(_ counts: Counts) -> [CountBadge] {
        StatusSummary.visible(in: counts).map { status in
            CountBadge(
                label: status.rawValue,
                value: status.value(in: counts),
                color: color(for: status)
            )
        }
    }

    /// Idle uses a solid white rather than the row dot's translucent white, so
    /// the number inside a disc or pill stays legible.
    private static func color(for status: StatusCount) -> Color {
        switch status {
        case .blocked: return HUDTheme.blocked
        case .working: return HUDTheme.working
        case .done: return HUDTheme.done
        case .idle: return Color.white.opacity(0.82)
        }
    }

    private func countDisc(_ value: Int, color: Color) -> some View {
        Text(value > 99 ? "99+" : String(value))
            .hudFont(size: value > 9 ? 9.5 : 11, weight: .bold, monospacedDigit: true)
            .foregroundStyle(Color.black.opacity(0.78))
            .frame(width: 22, height: 22)
            .background(Circle().fill(color))
            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
    }

    private var collapsedHelp: String {
        guard let board else { return "展开 Agent HUD" }
        let c = board.counts
        return "展开 Agent HUD · \(c.blocked) 等待确认 / \(c.working) 运行中 / \(c.done) 已完成 / \(c.idle) 空闲 / \(c.total) 个"
    }

    @ViewBuilder
    private var countsInline: some View {
        if let board {
            // Same set the folded tab shows, so the header cannot drift from it.
            ForEach(Self.statusBadges(board.counts)) { badge in
                countPill(badge.value, color: badge.color)
            }
            if !board.herdrAvailable {
                Image(systemName: "exclamationmark.triangle.fill")
                    .hudFont(size: 10)
                    .foregroundStyle(HUDTheme.blocked)
                    .help("Herdr 未连接")
            }
        }
    }

    private var layoutButton: some View {
        Button {
            store.setLayout(store.layoutMode == .vertical ? .horizontal : .vertical)
        } label: {
            Text(store.layoutMode == .vertical ? "顶部" : "侧边")
                .hudFont(size: 10, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.4))
        }
        .buttonStyle(.plain)
        .help(store.layoutMode == .vertical ? "变成顶部横向条" : "变成右侧竖列")
    }

    private func countPill(_ value: Int, color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 6, height: 6)
            // Capped like the folded tab's disc, and never allowed to wrap: a
            // wrapped number is far worse than a clipped one in a 160 pt header.
            Text(value > 99 ? "99+" : String(value))
                .hudFont(size: compact ? 10 : 11, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(Color.white.opacity(0.85))
                .fixedSize()
        }
        .fixedSize()
    }

    private var groupedRows: [WorkspaceGroup] { WorkspaceGrouping.groups(from: rows) }

    private var horizontalGroups: [WorkspaceGroup] { WorkspaceGrouping.groups(from: horizontalRows) }

    @ViewBuilder
    private var verticalContent: some View {
        if let board {
            if rows.isEmpty {
                emptyState(board)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        squadSection(board)
                        ForEach(groupedRows) { group in
                            let isCollapsed = collapsedWorkspaces.contains(group.workspace)
                            workspaceSectionHeader(group.workspace, count: group.rows.count, collapsed: isCollapsed)
                            if !isCollapsed {
                                ForEach(group.rows) { row in
                                    AgentRowView(row: row, compact: compact) { store.focus(row) }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                if !showAll && !board.rows.isEmpty {
                    revealAllButton(board)
                }
            }
        } else {
            loadingState
        }
    }

    // MARK: squad

    private func squadSection(_ board: Board) -> some View {
        Group {
            if let squad = board.squads.first {
                VStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Image(systemName: squadCollapsed ? "chevron.right" : "chevron.down")
                            .hudFont(size: compact ? 7 : 8, weight: .bold)
                            .foregroundStyle(Color.white.opacity(0.30))
                            .frame(width: 10)
                        Text("编队")
                            .hudFont(size: compact ? 9 : 10, weight: .semibold)
                            .foregroundStyle(Color.white.opacity(0.45))
                        Text("\(squad.presentCount)/\(squad.members.count)")
                            .hudFont(size: compact ? 8 : 9, weight: .medium, monospacedDigit: true)
                            .foregroundStyle(Color.white.opacity(0.30))
                        if squad.activeCount > 0 {
                            Text("\(squad.activeCount) 活跃")
                                .hudFont(size: compact ? 8 : 9, weight: .semibold)
                                .foregroundStyle(HUDTheme.working.opacity(0.85))
                        }
                        Spacer()
                    }
                    .padding(.horizontal, compact ? 9 : 12)
                    .padding(.top, 10)
                    .padding(.bottom, 2)
                    .contentShape(Rectangle())
                    .onTapGesture { toggleSquad() }

                    if !squadCollapsed {
                        ForEach(squad.members.filter { $0.isLead }) { member in
                            squadLeadRow(member, board: board)
                        }
                        HStack {
                            Rectangle()
                                .fill(Color.white.opacity(0.10))
                                .frame(width: 1, height: 6)
                                .padding(.leading, compact ? 25 : 28)
                            Spacer()
                        }
                        ForEach(Array(squad.members.filter { !$0.isLead }.enumerated()), id: \.element.id) { index, member in
                            let nonLeads = squad.members.filter { !$0.isLead }
                            squadMemberRow(member, board: board, last: index == nonLeads.count - 1)
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.branch")
                                .hudFont(size: 7)
                            Text("同机 peer 消息 · 负责人中转")
                                .hudFont(size: 8)
                        }
                        .foregroundStyle(Color.white.opacity(0.24))
                        .padding(.horizontal, compact ? 12 : 16)
                        .padding(.top, 3)
                        .padding(.bottom, 6)
                    }
                }
            }
        }
    }

    private func squadLeadRow(_ member: SquadMemberStatus, board: Board) -> some View {
        Button {
            focusSquad(member, board: board)
        } label: {
            HStack(spacing: 6) {
                PulseDot(color: HUDTheme.status(member.status), pulsing: member.status == "working" || member.status == "blocked")
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(member.name)
                            .hudFont(size: compact ? 10.5 : 11.5, weight: .semibold)
                            .foregroundStyle(Color.white.opacity(0.92))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text("负责人")
                            .hudFont(size: 8, weight: .semibold)
                            .foregroundStyle(HUDTheme.claude)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(HUDTheme.claude.opacity(0.16))
                            .clipShape(Capsule())
                    }
                    if !compact {
                        Text(member.role)
                            .hudFont(size: 8.5)
                            .foregroundStyle(Color.white.opacity(0.38))
                            .lineLimit(1)
                    }
                    ClaudeUsageBadge(usage: member.usage, size: compact ? 9.5 : 10.5)
                }
                Spacer(minLength: 2)
                Text(squadStatusText(member.status))
                    .hudFont(size: compact ? 8.5 : 9, weight: .semibold)
                    .foregroundStyle(HUDTheme.status(member.status).opacity(0.9))
            }
            .padding(.horizontal, compact ? 9 : 12)
            .padding(.vertical, compact ? 5 : 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .padding(.horizontal, compact ? 9 : 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func squadMemberRow(_ member: SquadMemberStatus, board: Board, last: Bool) -> some View {
        Button {
            focusSquad(member, board: board)
        } label: {
            HStack(alignment: .top, spacing: 5) {
                Text(last ? "└─" : "├─")
                    .hudFont(size: compact ? 8 : 9, design: .monospaced)
                    .foregroundStyle(Color.white.opacity(0.22))
                PulseDot(color: HUDTheme.status(member.status), pulsing: member.status == "working" || member.status == "blocked")
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(member.name)
                            .hudFont(size: compact ? 10.5 : 11.5, weight: .medium)
                            .foregroundStyle(Color.white.opacity(0.86))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if !compact {
                            Text(member.role)
                                .hudFont(size: 8.5)
                                .foregroundStyle(Color.white.opacity(0.35))
                                .lineLimit(1)
                        }
                    }
                    ClaudeUsageBadge(usage: member.usage, size: compact ? 9.5 : 10.5)
                }
                Spacer(minLength: 2)
                Text(squadStatusText(member.status))
                    .hudFont(size: 8.5, weight: .semibold)
                    .foregroundStyle(HUDTheme.status(member.status).opacity(0.9))
            }
            .padding(.horizontal, compact ? 12 : 16)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(member.paneId == nil)
    }

    private func squadChips(_ squad: SquadStatus, board: Board) -> some View {
        HStack(spacing: 5) {
            Text("编队")
                .hudFont(size: 9, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.40))
            ForEach(squad.members) { member in
                Button {
                    focusSquad(member, board: board)
                } label: {
                    HStack(spacing: 4) {
                        PulseDot(color: HUDTheme.status(member.status), pulsing: member.status == "working" || member.status == "blocked")
                        Text(member.name)
                            .hudFont(size: 10.5, weight: .semibold)
                            .foregroundStyle(Color.white.opacity(0.86))
                            .lineLimit(1)
                            .frame(maxWidth: 120, alignment: .leading)
                        if member.isLead {
                            Text("负责人")
                                .hudFont(size: 7.5, weight: .semibold)
                                .foregroundStyle(HUDTheme.claude)
                        }
                        Text(squadStatusText(member.status))
                            .hudFont(size: 8.5, weight: .semibold)
                            .foregroundStyle(HUDTheme.status(member.status).opacity(0.9))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(member.paneId == nil)
            }
            horizontalGroupSeparator
        }
    }

    private func focusSquad(_ member: SquadMemberStatus, board: Board) {
        guard let paneId = member.paneId,
              let row = board.rows.first(where: { $0.id == paneId }) else { return }
        store.focus(row)
    }

    private func toggleSquad() {
        squadCollapsed.toggle()
        UserDefaults.standard.set(squadCollapsed, forKey: HUDSettings.Key.squadCollapsed)
    }

    private func squadStatusText(_ status: String) -> String {
        switch status {
        case "working": return "运行中"
        case "blocked": return "等待确认"
        case "idle": return "空闲"
        case "done": return "完成"
        case "missing": return "未运行"
        default: return status
        }
    }

    private func workspaceSectionHeader(_ label: String, count: Int, collapsed: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: collapsed ? "chevron.right" : "chevron.down")
                .hudFont(size: compact ? 7 : 8, weight: .bold)
                .foregroundStyle(Color.white.opacity(0.30))
                .frame(width: 10)
            Text(label)
                .hudFont(size: compact ? 9 : 10, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.45))
                .lineLimit(1)
            Text(String(count))
                .hudFont(size: compact ? 8 : 9, weight: .medium, monospacedDigit: true)
                .foregroundStyle(Color.white.opacity(0.30))
            Spacer()
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .contentShape(Rectangle())
        .onTapGesture { toggleWorkspace(label) }
    }

    private func toggleWorkspace(_ label: String) {
        if collapsedWorkspaces.contains(label) {
            collapsedWorkspaces.remove(label)
        } else {
            collapsedWorkspaces.insert(label)
        }
        UserDefaults.standard.set(Array(collapsedWorkspaces), forKey: HUDSettings.Key.collapsedWorkspaces)
    }

    private func emptyState(_ board: Board) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.zzz")
                .hudFont(size: 18, weight: .light)
                .foregroundStyle(Color.white.opacity(0.35))
            Text(board.rows.isEmpty ? "没有在运行的 agent" : "没有活跃 agent")
                .hudFont(size: 12)
                .foregroundStyle(Color.white.opacity(0.55))
            if !board.rows.isEmpty {
                Button("显示全部 \(board.counts.total) 个") { showAll = true }
                    .buttonStyle(.plain)
                    .hudFont(size: 11, weight: .semibold)
                    .foregroundStyle(HUDTheme.claude)
            }
            if let error = board.herdrError {
                Text(error)
                    .hudFont(size: 10)
                    .foregroundStyle(Color.white.opacity(0.35))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private var loadingState: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("正在读取 Herdr…")
                .hudFont(size: 11)
                .foregroundStyle(Color.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 22)
    }

    private func revealAllButton(_ board: Board) -> some View {
        Button {
            showAll = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.down").hudFont(size: 8, weight: .bold)
                Text("显示全部 \(board.counts.total) 个")
                    .hudFont(size: compact ? 9.5 : 10.5, weight: .medium)
            }
            .foregroundStyle(Color.white.opacity(0.45))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var verticalFooter: some View {
        HStack(spacing: compact ? 5 : 8) {
            filterButton
            settingsButton
            Spacer(minLength: 2)
            if let board, !board.machines.isEmpty {
                ForEach(board.machines, id: \.label) { machine in
                    if compact {
                        Circle()
                            .fill(machineColor(machine))
                            .frame(width: 5, height: 5)
                            .help("\(machine.label) \(machine.error ?? "\(machine.agentCount) 个 agent")")
                    } else {
                        machinePill(machine)
                    }
                }
            }
            if let board, let error = board.herdrError, !compact {
                Text("Herdr 未连接")
                    .hudFont(size: 9.5)
                    .foregroundStyle(HUDTheme.blocked.opacity(0.85))
                    .lineLimit(1)
                    .help(error)
            }
            Text(HUDFormat.clock(board?.generatedAt))
                .hudFont(size: compact ? 8.5 : 9.5, monospacedDigit: true)
                .foregroundStyle(Color.white.opacity(0.30))
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 6 : 7)
    }

    private func machineColor(_ machine: MachineView) -> Color {
        if machine.available { return HUDTheme.working }
        return machine.error != nil ? Color(red: 1.0, green: 0.42, blue: 0.38) : HUDTheme.blocked
    }

    private var filterButton: some View {
        Button {
            showAll.toggle()
        } label: {
            Text(showAll ? "全部" : "最近10")
                .hudFont(size: compact ? 9 : 10, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.55))
        }
        .buttonStyle(.plain)
        .help(showAll ? "只显示最近活跃的 10 个 agent" : "显示全部 agent")
    }

    private func machinePill(_ machine: MachineView) -> some View {
        let color: Color = machine.available
            ? HUDTheme.working
            : (machine.error != nil ? Color(red: 1.0, green: 0.42, blue: 0.38) : HUDTheme.blocked)
        let suffix = machine.available ? "" : (machine.loading ? "…" : "×")
        return HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(machine.label + suffix)
                .hudFont(size: 9.5, weight: .medium)
                .foregroundStyle(Color.white.opacity(0.45))
                .lineLimit(1)
        }
        .help(machine.error ?? "\(machine.agentCount) 个 agent")
    }

    // MARK: horizontal (top edge)

    private var horizontalBody: some View {
        HStack(spacing: 10) {
            Text("AGENTS")
                .hudFont(size: 10, weight: .bold)
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.55))

            countsInline

            verticalRule

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if let board {
                        if let squad = board.squads.first {
                            squadChips(squad, board: board)
                        }
                        if horizontalRows.isEmpty {
                            Text(board.rows.isEmpty ? "没有在运行的 agent" : "没有活跃 agent")
                                .hudFont(size: 11)
                                .foregroundStyle(Color.white.opacity(0.45))
                                .padding(.horizontal, 4)
                        } else {
                            ForEach(Array(horizontalGroups.enumerated()), id: \.element.id) { index, group in
                                if index > 0 { horizontalGroupSeparator }
                                Text(group.workspace)
                                    .hudFont(size: 9, weight: .semibold)
                                    .foregroundStyle(Color.white.opacity(0.40))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: 90, alignment: .leading)
                                    .help(group.workspace)
                                ForEach(group.rows) { row in
                                    AgentChipView(row: row) { store.focus(row) }
                                }
                            }
                        }
                    } else {
                        Text("正在读取 Herdr…")
                            .hudFont(size: 11)
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                }
                .padding(.vertical, 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            verticalRule

            if let board {
                ForEach(board.machines, id: \.label) { machine in
                    machinePill(machine)
                }
            }

            horizontalFilterButton
            layoutButton
            settingsButton
            Text(HUDFormat.clock(board?.generatedAt))
                .hudFont(size: 9, monospacedDigit: true)
                .foregroundStyle(Color.white.opacity(0.30))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxHeight: .infinity)
    }

    /// Thin rule between workspace groups in the top strip.
    private var horizontalGroupSeparator: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(width: 1, height: 18)
            .padding(.horizontal, 2)
    }

    private var settingsButton: some View {
        Button {
            SettingsWindowController.shared.show()
        } label: {
            Image(systemName: "gearshape")
                .hudFont(size: compact ? 9.5 : 10.5, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.42))
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("设置")
    }

    private var horizontalFilterButton: some View {
        Button {
            horizontalAll.toggle()
        } label: {
            Text(horizontalAll ? "全部" : "最近10")
                .hudFont(size: 9.5, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.5))
        }
        .buttonStyle(.plain)
        .help(horizontalAll ? "只显示最近活跃的 10 个 agent" : "显示全部 agent")
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
    }

    private var verticalRule: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(width: 0.5)
    }
}

// MARK: - Vertical row

struct AgentRowView: View {
    let row: AgentRow
    var compact: Bool = false
    let onTap: () -> Void
    @State private var hovering = false

    private var statusColor: Color { HUDTheme.status(row.status) }

    var body: some View {
        Group {
            if compact {
                compactBody
            } else {
                regularBody
            }
        }
    }

    private var compactBody: some View {
        HStack(spacing: 6) {
            PulseDot(color: statusColor, pulsing: row.isActive)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .hudFont(size: 11.5, weight: .semibold)
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 4) {
                    Text(statusLabel)
                        .hudFont(size: 9, weight: .semibold)
                        .foregroundStyle(statusColor.opacity(0.9))
                    Spacer(minLength: 0)
                    if let relative = HUDFormat.relative(row.lastActiveAt) {
                        Text(relative)
                            .hudFont(size: 8.5, weight: .medium, monospacedDigit: true)
                            .foregroundStyle(Color.white.opacity(0.30))
                    }
                }
                usageLine
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(hovering ? Color.white.opacity(0.06) : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { onTap() }
        .help(tip)
    }

    private var regularBody: some View {
        HStack(spacing: 8) {
            PulseDot(color: statusColor, pulsing: row.isActive)
            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text(row.name)
                        .hudFont(size: 12.5, weight: .semibold)
                        .foregroundStyle(Color.white.opacity(0.92))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    kindBadge
                    if let machine = row.machine {
                        machineBadge(machine)
                    }
                }
                HStack(spacing: 6) {
                    Text(statusLabel)
                        .hudFont(size: 9.5, weight: .semibold)
                        .foregroundStyle(statusColor.opacity(0.9))
                    if let cwd = row.cwd, !cwd.isEmpty {
                        Text((cwd as NSString).lastPathComponent)
                            .hudFont(size: 9.5)
                            .foregroundStyle(Color.white.opacity(0.32))
                            .lineLimit(1)
                    }
                }
                usageLine
            }
            Spacer(minLength: 4)
            if let relative = HUDFormat.relative(row.lastActiveAt) {
                Text(relative)
                    .hudFont(size: 9.5, weight: .medium, monospacedDigit: true)
                    .foregroundStyle(Color.white.opacity(0.28))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(hovering ? Color.white.opacity(0.06) : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { onTap() }
        .help(tip)
    }

    private var usageLine: some View {
        ClaudeUsageBadge(usage: row.usage, size: compact ? 9.5 : 11)
    }

    private var tip: String {
        var lines = [row.paneId.isEmpty ? "后台会话（只读）" : "点击跳到 Herdr · \(row.id)"]
        if let usage = row.usage {
            if let context = usage.contextTokens, let limit = usage.contextLimit {
                lines.append("context \(context) / \(limit)")
            }
            if let model = usage.model { lines.append(model) }
            if let rate = usage.tokensPerSecond { lines.append(String(format: "%.1f t/s", rate)) }
        }
        return lines.joined(separator: "\n")
    }

    private var kindBadge: some View {
        Text(kindLetter(row.kind))
            .hudFont(size: 8.5, weight: .bold)
            .foregroundStyle(HUDTheme.kind(row.kind))
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(HUDTheme.kind(row.kind).opacity(0.14))
            .clipShape(Capsule())
    }

    private func kindLetter(_ kind: String) -> String {
        switch kind {
        case "claude": return "C"
        case "opencode": return "OC"
        case "codex": return "CX"
        case "pi": return "π"
        default: return "?"
        }
    }

    private func machineBadge(_ machine: String) -> some View {
        Text(machine)
            .hudFont(size: 8.5, weight: .semibold)
            .foregroundStyle(Color.white.opacity(0.45))
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Color.white.opacity(0.07))
            .clipShape(Capsule())
            .lineLimit(1)
    }

    private var statusLabel: String {
        switch row.status {
        case "working": return "运行中"
        case "blocked": return "等待确认"
        case "idle": return "空闲"
        case "done": return "完成"
        default: return "未知"
        }
    }
}

// MARK: - Horizontal chip

struct AgentChipView: View {
    let row: AgentRow
    let onTap: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            PulseDot(color: HUDTheme.status(row.status), pulsing: row.isActive)
            Text(row.name)
                .hudFont(size: 11.5, weight: .semibold)
                .foregroundStyle(Color.white.opacity(0.9))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 150, alignment: .leading)
            Text(kindLetter)
                .hudFont(size: 8.5, weight: .bold)
                .foregroundStyle(HUDTheme.kind(row.kind))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(HUDTheme.kind(row.kind).opacity(0.14))
                .clipShape(Capsule())
            if let machine = row.machine {
                Text(machine)
                    .hudFont(size: 8.5, weight: .semibold)
                    .foregroundStyle(Color.white.opacity(0.45))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.white.opacity(0.07))
                    .clipShape(Capsule())
                    .lineLimit(1)
            }
            if let model = ClaudeUsageFormat.modelName(row.usage?.model) {
                Text(model)
                    .hudFont(size: 8.5, weight: .medium)
                    .foregroundStyle(Color(red: 0.74, green: 0.66, blue: 1.0))
                    .lineLimit(1)
            }
            Text(statusLabel)
                .hudFont(size: 9, weight: .semibold)
                .foregroundStyle(HUDTheme.status(row.status).opacity(0.9))
            if let relative = HUDFormat.relative(row.lastActiveAt) {
                Text(relative)
                    .hudFont(size: 9, weight: .medium, monospacedDigit: true)
                    .foregroundStyle(Color.white.opacity(0.28))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.white.opacity(hovering ? 0.09 : 0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { onTap() }
        .help("点击跳到 Herdr · \(row.id)")
    }

    private var kindLetter: String {
        switch row.kind {
        case "claude": return "C"
        case "opencode": return "OC"
        case "codex": return "CX"
        case "pi": return "π"
        default: return "?"
        }
    }

    private var statusLabel: String {
        switch row.status {
        case "working": return "运行中"
        case "blocked": return "等待确认"
        case "idle": return "空闲"
        case "done": return "完成"
        default: return "未知"
        }
    }
}

// MARK: - Usage badge

/// Vivid context/speed badge shared by agent rows and the squad tree.
struct ClaudeUsageBadge: View {
    let usage: ClaudeUsage?
    var size: CGFloat = 10.5

    var body: some View {
        if let usage,
           let context = usage.contextTokens,
           let limit = usage.contextLimit {
            HStack(spacing: 4) {
                if let model = ClaudeUsageFormat.modelName(usage.model) {
                    Text(model)
                        .foregroundStyle(modelColor)
                    Text("·")
                        .foregroundStyle(Color.white.opacity(0.25))
                }
                Text("ctx \(ClaudeUsageFormat.tokens(context))/\(ClaudeUsageFormat.tokens(limit))" +
                     (ClaudeUsageFormat.percent(context, limit).map { " (\($0))" } ?? ""))
                    .foregroundStyle(contextColor(context, limit))
                if let rate = usage.tokensPerSecond, rate > 0 {
                    Text("·")
                        .foregroundStyle(Color.white.opacity(0.25))
                    Text("\(ClaudeUsageFormat.rate(rate)) t/s")
                        .foregroundStyle(rateColor)
                }
            }
            .hudFont(size: size, monospacedDigit: true)
            .lineLimit(1)
        }
    }

    private var rateColor: Color {
        Color(red: 0.42, green: 0.85, blue: 1.0)
    }

    private var modelColor: Color {
        Color(red: 0.74, green: 0.66, blue: 1.0)
    }

    private func contextColor(_ context: Int, _ limit: Int) -> Color {
        let fraction = limit > 0 ? Double(context) / Double(limit) : 0
        if fraction >= 0.85 { return Color(red: 1.0, green: 0.38, blue: 0.38) }
        if fraction >= 0.6 { return Color(red: 1.0, green: 0.78, blue: 0.30) }
        return Color(red: 0.35, green: 0.95, blue: 0.62)
    }
}

// MARK: - Pieces

struct PulseDot: View {
    let color: Color
    var pulsing: Bool = false
    @State private var dim = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .opacity(pulsing ? (dim ? 0.35 : 1.0) : 1.0)
            .animation(
                pulsing ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true) : .default,
                value: dim
            )
            .onAppear { dim = pulsing }
            .onChange(of: pulsing) { value in dim = value }
    }
}

struct VisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
