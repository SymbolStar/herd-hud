import Foundation

/// The Brain contract squad: `brain design` coordinates, the other three own one
/// side each. Session ids are stable across renames; they match the DSH board's
/// squad definition.
struct SquadMemberDefinition: Equatable {
    let sessionId: String
    let name: String
    let role: String
    let lead: Bool
}

/// A squad the HUD watches: a display name plus its members.
///
/// `SquadDefinition.current` is what the app reads. It comes from
/// `~/.config/agent-hud/config.json` when that file defines a squad, and from
/// `builtIn` otherwise, so an install that never touches the config keeps the
/// Brain squad. Setting `"squad": {"members": []}` turns the feature off.
struct SquadSpec: Equatable {
    var name: String
    var members: [SquadMemberDefinition]

    var isEmpty: Bool { members.isEmpty }
}

enum SquadDefinition {
    /// Overridden once at launch from the config file.
    private static var override: SquadSpec?

    static func configure(with spec: SquadSpec?) {
        override = spec
    }

    static var current: SquadSpec { override ?? builtIn }

    static var name: String { current.name }
    static var members: [SquadMemberDefinition] { current.members }

    static let builtInName = "Brain 编队"

    static let builtIn = SquadSpec(name: builtInName, members: builtInMembers)

    static let builtInMembers: [SquadMemberDefinition] = [
        SquadMemberDefinition(
            sessionId: "cefa7b99-ecd9-4e49-aa86-276bd282aae8",
            name: "brain design",
            role: "负责人 · 统筹 / 契约",
            lead: true
        ),
        SquadMemberDefinition(
            sessionId: "54bf2f2c-c8e9-4550-9be9-b51c9d7c8a1f",
            name: "brian flow",
            role: "Brain 侧设计",
            lead: false
        ),
        SquadMemberDefinition(
            sessionId: "da678041-06ef-4da0-8229-c60d4cc8fda1",
            name: "agent hub dev",
            role: "Her 侧接入",
            lead: false
        ),
        SquadMemberDefinition(
            sessionId: "1d256859-4792-4382-a908-2e283406ba64",
            name: "nexus dev",
            role: "Nexus / Core 侧",
            lead: false
        ),
        SquadMemberDefinition(
            sessionId: "1a052cd2-c634-4798-89b8-920e39f15887",
            name: "kelly",
            role: "编队成员（待定）",
            lead: false
        ),
    ]
}

/// Pure completion rule, kept separate so the Swift unit tests can cover it.
enum SquadTransition {
    static func normalize(_ status: String) -> String {
        switch status {
        case "busy": return "working"
        case "idle": return "idle"
        case "working", "blocked", "done": return status
        default: return status
        }
    }

    /// True when the agent was executing and has now settled (idle/done).
    static func isCompletion(previous: String?, current: String) -> Bool {
        guard let previous else { return false }
        let before = normalize(previous)
        let now = normalize(current)
        guard before == "working" else { return false }
        return now == "idle" || now == "done"
    }
}

/// Watches the four squad sessions and fires one notification per completed turn.
///
/// Statuses come from the Herdr board (for the pane-hosted members) plus
/// `~/.claude/sessions/<pid>.json` (so the background `brain design` session is
/// covered too). Only observed transitions notify, never the initial snapshot.
final class SquadWatcher {
    private var previous: [String: String] = [:]
    private var notifiedAt: [String: Date] = [:]
    private var registryStatuses: [String: String] = [:]
    private var registryReadAt = Date.distantPast

    func observe(board: Board?, now: Date) {
        var statuses: [String: String] = [:]
        if let board {
            for row in board.rows where row.kind == "claude" {
                if let sessionId = row.sessionId {
                    statuses[sessionId] = row.status
                }
            }
        }
        for (sessionId, status) in readClaudeRegistry(now: now) where statuses[sessionId] == nil {
            statuses[sessionId] = status
        }

        for member in SquadDefinition.members {
            guard let status = statuses[member.sessionId] else { continue }
            let normalized = SquadTransition.normalize(status)
            let previousStatus = previous[member.sessionId]
            previous[member.sessionId] = normalized
            guard SquadTransition.isCompletion(previous: previousStatus, current: normalized) else {
                continue
            }
            let last = notifiedAt[member.sessionId] ?? .distantPast
            guard now.timeIntervalSince(last) > 15 else { continue }
            notifiedAt[member.sessionId] = now
            HUDLog.write("squad completion: \(member.name) (\(member.role))")
            NotificationPresenter.shared.notifyCompletion(agentName: member.name, role: member.role)
        }
    }

    private func readClaudeRegistry(now: Date) -> [String: String] {
        guard now.timeIntervalSince(registryReadAt) >= 2 else { return registryStatuses }
        registryReadAt = now
        let directory = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".claude/sessions", isDirectory: true)
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) else {
            return registryStatuses
        }
        var statuses: [String: String] = [:]
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let sessionId = object["sessionId"] as? String,
                  let status = object["status"] as? String else {
                continue
            }
            statuses[sessionId] = status
        }
        registryStatuses = statuses
        return statuses
    }
}
