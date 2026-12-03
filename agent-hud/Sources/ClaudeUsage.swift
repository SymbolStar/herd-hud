import Foundation

/// Per-Claude-session usage read from the tail of its transcript:
/// current context size, model context limit, and a rolling output-token rate.
struct ClaudeUsage: Codable, Equatable {
    var contextTokens: Int?
    var contextLimit: Int?
    var tokensPerSecond: Double?
    var model: String?
}

enum ClaudeUsageFormat {
    static func tokens(_ value: Int) -> String {
        if value >= 1_000_000 {
            let millions = Double(value) / 1_000_000
            let text = String(format: "%.1fM", millions)
            return text.replacingOccurrences(of: ".0M", with: "M")
        }
        if value >= 1_000 {
            let thousands = Double(value) / 1_000
            let text = String(format: "%.1fk", thousands)
            return text.replacingOccurrences(of: ".0k", with: "k")
        }
        return "\(value)"
    }

    static func percent(_ context: Int, _ limit: Int) -> String? {
        guard limit > 0 else { return nil }
        let value = Int((Double(context) / Double(limit) * 100).rounded())
        return "\(value)%"
    }

    static func rate(_ value: Double) -> String {
        String(format: "%.0f", value)
    }

    /// `claude-opus-5-5` → `Opus 5.5`, `claude-sonnet-5` → `Sonnet 5`.
    static func modelName(_ raw: String?) -> String? {
        guard var name = raw, !name.isEmpty else { return nil }
        if name.hasPrefix("claude-") {
            name.removeFirst("claude-".count)
        }
        let parts = name.split(separator: "-").map(String.init)
        guard let family = parts.first, !family.isEmpty else { return raw }
        let version = parts.dropFirst().joined(separator: ".")
        let capitalised = family.prefix(1).uppercased() + family.dropFirst()
        return version.isEmpty ? capitalised : "\(capitalised) \(version)"
    }
}

enum ClaudeUsageParser {
    /// Parses the `## Context Usage` block printed by `/context`.
    static func contextUsage(in text: String) -> (tokens: Int, limit: Int, model: String?)? {
        let pattern = "Tokens:\\*\\*\\s*([0-9.]+)\\s*([kKmM]?)\\s*/\\s*([0-9.]+)\\s*([kKmM]?)"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let tokens = group(match, 1, in: text).flatMap(number),
              let limit = group(match, 3, in: text).flatMap(number) else {
            return nil
        }
        let tokenUnit = group(match, 2, in: text) ?? ""
        let limitUnit = group(match, 4, in: text) ?? ""
        let modelPattern = "Model:\\*\\*\\s*([A-Za-z0-9._-]+)"
        var model: String?
        if let modelRegex = try? NSRegularExpression(pattern: modelPattern),
           let modelMatch = modelRegex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            model = group(modelMatch, 1, in: text)
        }
        return (scale(tokens, tokenUnit), scale(limit, limitUnit), model)
    }

    /// Parses `/autocompact` stdout: "Auto-compact window for Opus 5 set to 600k tokens".
    static func autoCompactWindow(in text: String) -> Int? {
        let pattern = "Auto-compact window for .*? (?:set to|unchanged:)\\s*([0-9.]+)\\s*([kKmM]?)\\s*tokens"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let value = group(match, 1, in: text).flatMap(number) else {
            return nil
        }
        return scale(value, group(match, 2, in: text) ?? "")
    }

    private static func group(_ match: NSTextCheckingResult, _ index: Int, in text: String) -> String? {
        guard let range = Range(match.range(at: index), in: text) else { return nil }
        return String(text[range])
    }

    private static func number(_ text: String) -> Double? {
        Double(text)
    }

    private static func scale(_ value: Double, _ unit: String) -> Int {
        switch unit.lowercased() {
        case "k": return Int((value * 1_000).rounded())
        case "m": return Int((value * 1_000_000).rounded())
        default: return Int(value.rounded())
        }
    }
}

enum ClaudeContextWindow {
    struct Settings {
        var autoCompactWindows: [String: Int] = [:]
        var maxContext: Int = 0
    }

    private static var cached = Settings()
    private static var loadedAt = Date.distantPast

    /// The effective window Claude will fill before auto-compaction:
    /// `modelSettings.<model>.autoCompactWindow` (the `/autocompact` setting),
    /// falling back to `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, then per-model defaults.
    static func limit(for model: String?) -> Int {
        refreshIfNeeded()
        return effectiveLimit(model: model, settings: cached)
    }

    static func effectiveLimit(model: String?, settings: Settings) -> Int {
        let name = model ?? ""
        if let window = settings.autoCompactWindows[name], window > 0 {
            return window
        }
        if settings.maxContext > 0 { return settings.maxContext }
        let lower = name.lowercased()
        if lower.contains("opus-5") || lower.contains("sonnet-5") || lower.contains("fable-5") {
            return 1_000_000
        }
        return 200_000
    }

    private static func refreshIfNeeded() {
        guard Date().timeIntervalSince(loadedAt) > 10 else { return }
        loadedAt = Date()
        let url = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        var fresh = Settings()
        if let models = object["modelSettings"] as? [String: Any] {
            for (model, value) in models {
                guard let entry = value as? [String: Any],
                      let window = entry["autoCompactWindow"] as? NSNumber,
                      window.intValue > 0 else { continue }
                fresh.autoCompactWindows[model] = window.intValue
            }
        }
        if let env = object["env"] as? [String: Any] {
            if let number = env["CLAUDE_CODE_MAX_CONTEXT_TOKENS"] as? NSNumber {
                fresh.maxContext = number.intValue
            } else if let text = env["CLAUDE_CODE_MAX_CONTEXT_TOKENS"] as? String,
                      let value = Int(text) {
                fresh.maxContext = value
            }
        }
        cached = fresh
    }
}

/// Incrementally tails `~/.claude/projects/*/<sessionId>.jsonl` so the HUD can
/// show context usage and output speed without re-reading whole transcripts.
final class ClaudeUsageTracker {
    private struct Request {
        var ref: String
        var outputTokens: Int
        var duration: Double
    }

    private struct FileState {
        var url: URL
        var offset: UInt64
        var buffer = Data()
        var dropPartialLine = true
        var contextTokens: Int?
        var contextLimit: Int?
        var contextLimitOverride: Int?
        var model: String?
        var requestStarts: [String: Date] = [:]
        var requestOrder: [String] = []
        var requests: [Request] = []
    }

    private var states: [String: FileState] = [:]
    private var transcriptURLs: [String: URL] = [:]
    private var missingUntil: [String: Date] = [:]

    private static let initialTailBytes: UInt64 = 2 * 1024 * 1024
    private static let maxChunkBytes = 4 * 1024 * 1024

    private static let fractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let plainFormatter = ISO8601DateFormatter()

    func refresh(sessionIds: [String]) -> [String: ClaudeUsage] {
        let wanted = Set(sessionIds)
        // Keep memory bounded: forget sessions that are no longer on the board.
        states = states.filter { wanted.contains($0.key) }
        transcriptURLs = transcriptURLs.filter { wanted.contains($0.key) }
        missingUntil = missingUntil.filter { wanted.contains($0.key) }

        var result: [String: ClaudeUsage] = [:]
        for sessionId in wanted {
            guard let url = transcriptURL(for: sessionId, now: Date()) else { continue }
            if states[sessionId] == nil, let state = makeState(url: url) {
                states[sessionId] = state
            }
            guard var state = states[sessionId] else { continue }
            drain(&state)
            states[sessionId] = state
            result[sessionId] = ClaudeUsage(
                contextTokens: state.contextTokens,
                contextLimit: state.contextLimitOverride ?? state.contextLimit,
                tokensPerSecond: rollingRate(state),
                model: state.model
            )
        }
        return result
    }

    // MARK: transcript lookup

    private func transcriptURL(for sessionId: String, now: Date) -> URL? {
        if let cached = transcriptURLs[sessionId] { return cached }
        if let until = missingUntil[sessionId], now < until { return nil }
        let base = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent(".claude/projects", isDirectory: true)
        guard let dirs = try? FileManager.default.contentsOfDirectory(
            at: base,
            includingPropertiesForKeys: nil
        ) else {
            return nil
        }
        for dir in dirs where dir.hasDirectoryPath {
            let file = dir.appendingPathComponent("\(sessionId).jsonl")
            if FileManager.default.fileExists(atPath: file.path) {
                transcriptURLs[sessionId] = file
                return file
            }
        }
        missingUntil[sessionId] = now.addingTimeInterval(15)
        return nil
    }

    // MARK: file tailing

    private func makeState(url: URL) -> FileState? {
        guard let size = fileSize(url), size > 0 else { return nil }
        let start = size > Self.initialTailBytes ? size - Self.initialTailBytes : 0
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        try? handle.seek(toOffset: start)
        guard let data = try? handle.read(upToCount: Int(size - start)), !data.isEmpty else {
            return nil
        }
        var state = FileState(url: url, offset: size, dropPartialLine: start > 0)
        state.buffer = data
        parseBufferedLines(&state)
        return state
    }

    private func drain(_ state: inout FileState) {
        guard let size = fileSize(state.url) else { return }
        if size < state.offset {
            // Truncated/replaced transcript: start over.
            if let fresh = makeState(url: state.url) {
                state = fresh
            }
            return
        }
        guard size > state.offset else { return }

        guard let handle = try? FileHandle(forReadingFrom: state.url) else { return }
        defer { try? handle.close() }
        try? handle.seek(toOffset: state.offset)
        let want = min(Int(size - state.offset), Self.maxChunkBytes)
        guard let data = try? handle.read(upToCount: want), !data.isEmpty else { return }
        state.offset += UInt64(data.count)
        state.buffer.append(data)
        parseBufferedLines(&state)
    }

    private func fileSize(_ url: URL) -> UInt64? {
        // `URL.resourceValues` can serve a cached size; stat the path instead so
        // appended transcript lines are always noticed.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let number = attributes[.size] as? NSNumber else {
            return nil
        }
        return number.uint64Value
    }

    private func parseBufferedLines(_ state: inout FileState) {
        while let newline = state.buffer.firstIndex(of: 0x0A) {
            let line = state.buffer.subdata(in: 0..<newline)
            state.buffer.removeSubrange(0...newline)
            if state.dropPartialLine {
                state.dropPartialLine = false
                continue
            }
            parse(line: line, state: &state)
        }
    }

    // MARK: transcript records

    private func parse(line: Data, state: inout FileState) {
        // Cheap prefilter before JSON decoding.
        guard line.count < 4 * 1024 * 1024 else { return }
        let text = String(decoding: line, as: UTF8.self)
        let isRequest = text.contains("\"type\":\"api-request\"")
        let isAssistant = text.contains("\"type\":\"assistant\"")
        let isContext = text.contains("## Context Usage")
        let isAutoCompact = text.contains("Auto-compact window")
        let isCompactBoundary = text.contains("\"compact_boundary\"")
        guard isRequest || isAssistant || isContext || isAutoCompact || isCompactBoundary else { return }

        if isContext, let parsed = ClaudeUsageParser.contextUsage(in: text) {
            state.contextTokens = parsed.tokens
            state.contextLimitOverride = parsed.limit
            if let model = parsed.model { state.model = model }
            return
        }
        if isAutoCompact, let window = ClaudeUsageParser.autoCompactWindow(in: text) {
            state.contextLimitOverride = window
            return
        }

        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        if isCompactBoundary,
           let metadata = object["compactMetadata"] as? [String: Any],
           let post = metadata["postTokens"] as? NSNumber, post.intValue > 0 {
            state.contextTokens = post.intValue
            return
        }

        if isRequest {
            guard let id = object["id"] as? String,
                  let stamp = timestamp(object["timestamp"]) else { return }
            state.requestStarts[id] = stamp
            state.requestOrder.append(id)
            if state.requestOrder.count > 400 {
                let stale = state.requestOrder.prefix(200)
                for key in stale { state.requestStarts.removeValue(forKey: key) }
                state.requestOrder.removeFirst(200)
            }
            return
        }

        guard let message = object["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any] else { return }
        let input = intValue(usage["input_tokens"])
        let cacheCreate = intValue(usage["cache_creation_input_tokens"])
        let cacheRead = intValue(usage["cache_read_input_tokens"])
        let total = input + cacheCreate + cacheRead
        if total > 0 {
            state.contextTokens = total
            if let model = message["model"] as? String {
                state.model = model
                state.contextLimit = ClaudeContextWindow.limit(for: model)
            }
        }

        guard let output = intValue(usage["output_tokens"]) as Int?,
              output > 0,
              let ref = object["requestRef"] as? String,
              let start = state.requestStarts[ref],
              let stamp = timestamp(object["timestamp"]) else {
            return
        }
        let duration = stamp.timeIntervalSince(start)
        guard duration > 0.15 else { return }
        let request = Request(ref: ref, outputTokens: output, duration: duration)
        if let index = state.requests.firstIndex(where: { $0.ref == ref }) {
            state.requests[index] = request
        } else {
            state.requests.append(request)
            if state.requests.count > 12 { state.requests.removeFirst() }
        }
    }

    private func rollingRate(_ state: FileState) -> Double? {
        let recent = state.requests.filter { $0.duration > 0.25 && $0.outputTokens > 5 }
        guard !recent.isEmpty else { return nil }
        let output = recent.reduce(0) { $0 + $1.outputTokens }
        let duration = recent.reduce(0.0) { $0 + $1.duration }
        guard output > 0, duration > 0.25 else { return nil }
        return Double(output) / duration
    }

    private func timestamp(_ value: Any?) -> Date? {
        guard let text = value as? String else { return nil }
        return Self.fractionalFormatter.date(from: text) ?? Self.plainFormatter.date(from: text)
    }

    private func intValue(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String, let parsed = Int(text) { return parsed }
        return 0
    }
}
