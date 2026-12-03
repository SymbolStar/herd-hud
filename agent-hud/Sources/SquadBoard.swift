import Foundation

/// One Claude session from `~/.claude/sessions/<pid>.json`, reduced to what the
/// squad status view needs. Background sessions such as `brain design` are not
/// Herdr panes, so the registry is the only status source for them.
struct ClaudeSessionInfo: Equatable {
    let sessionId: String
    let name: String
    /// Raw registry status: `busy` / `idle` (mapped via SquadTransition).
    let status: String
    let updatedAt: Date?
    var pid: Int? = nil
    var cwd: String? = nil
}

enum ClaudeRegistry {
    static func load() -> [String: ClaudeSessionInfo] {
        let directory = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".claude/sessions", isDirectory: true)
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) else {
            return [:]
        }
        var result: [String: ClaudeSessionInfo] = [:]
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let sessionId = object["sessionId"] as? String else {
                continue
            }
            result[sessionId] = ClaudeSessionInfo(
                sessionId: sessionId,
                name: object["name"] as? String ?? "",
                status: object["status"] as? String ?? "idle",
                updatedAt: (object["updatedAt"] as? Double).map {
                    Date(timeIntervalSince1970: $0 / 1000)
                },
                pid: object["pid"] as? Int,
                cwd: object["cwd"] as? String
            )
        }
        return result
    }
}

struct SquadMemberStatus: Codable, Identifiable {
    var id: String { sessionId }
    let sessionId: String
    let name: String
    let role: String
    let isLead: Bool
    /// working / blocked / idle / done / missing
    let status: String
    let present: Bool
    /// Herdr row id for focus, when the member is a Herdr pane.
    let paneId: String?
    let machine: String?
    let lastActiveAt: Date?
    /// Context usage when a transcript is available (background members too).
    var usage: ClaudeUsage? = nil
}

struct SquadStatus: Codable, Identifiable {
    let id: String
    let name: String
    var members: [SquadMemberStatus]

    var presentCount: Int { members.filter { $0.present }.count }
    var activeCount: Int {
        members.filter { $0.present && ($0.status == "working" || $0.status == "blocked") }.count
    }
}

/// Resolves the built-in squad against the live Herdr rows first (pane-hosted
/// members) and the Claude session registry second (the background lead).
enum SquadBuilder {
    static func build(rows: [AgentRow], registry: [String: ClaudeSessionInfo]) -> [SquadStatus] {
        let spec = SquadDefinition.current
        var members: [SquadMemberStatus] = []
        for definition in spec.members {
            let row = rows.first { $0.kind == "claude" && $0.sessionId == definition.sessionId }
            let session = registry[definition.sessionId]
            let present = row != nil || session != nil
            let status: String
            if let row {
                status = row.status
            } else if let session {
                status = SquadTransition.normalize(session.status)
            } else {
                status = "missing"
            }
            members.append(
                SquadMemberStatus(
                    sessionId: definition.sessionId,
                    name: row?.name ?? (session?.name.isEmpty == false ? session?.name : definition.name) ?? definition.name,
                    role: definition.role,
                    isLead: definition.lead,
                    status: status,
                    present: present,
                    paneId: row?.id ?? row?.paneId,
                    machine: row?.machine,
                    lastActiveAt: row?.lastActiveAt ?? session?.updatedAt
                )
            )
        }
        // A squad where nobody is running says nothing useful and costs a
        // section's worth of panel; show it only once a member appears. This
        // also covers a configured-empty squad, whose loop adds no members.
        guard members.contains(where: { $0.present }) else { return [] }
        return [SquadStatus(id: "brain", name: spec.name, members: members)]
    }
}
