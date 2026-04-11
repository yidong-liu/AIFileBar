import Foundation

struct CodexFileEvent {
    let path: String
    let referencedAt: Date
    let isModified: Bool
}

final class CodexSessionWatcher: @unchecked Sendable {
    private let fileManager: FileManager
    private let sessionsRootURL: URL
    private var offsetsByFile: [String: UInt64] = [:]
    private let outputPathExtractor = OutputPathExtractor()

    init(
        fileManager: FileManager = .default,
        sessionsRootPath: String = NSString(string: "~/.codex/sessions").expandingTildeInPath
    ) {
        self.fileManager = fileManager
        sessionsRootURL = URL(fileURLWithPath: sessionsRootPath)
    }

    func poll() -> [CodexFileEvent] {
        guard let sessionFiles = recentSessionFiles(limit: 12) else {
            return []
        }

        let activePaths = Set(sessionFiles.map(\.path))
        offsetsByFile = offsetsByFile.filter { activePaths.contains($0.key) }

        var events: [CodexFileEvent] = []
        for fileURL in sessionFiles {
            events.append(contentsOf: readNewEvents(from: fileURL))
        }
        return events
    }

    private func recentSessionFiles(limit: Int) -> [URL]? {
        guard let enumerator = fileManager.enumerator(
            at: sessionsRootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        var files: [URL] = []
        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "jsonl" else { continue }
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey])
            guard values?.isRegularFile == true else { continue }
            files.append(fileURL)
        }

        return files
            .sorted {
                let left = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let right = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return left > right
            }
            .prefix(limit)
            .map { $0 }
    }

    private func readNewEvents(from fileURL: URL) -> [CodexFileEvent] {
        guard let attributes = try? fileManager.attributesOfItem(atPath: fileURL.path),
              let fileSize = attributes[.size] as? NSNumber else {
            return []
        }

        let path = fileURL.path
        let currentSize = UInt64(fileSize.int64Value)
        let previousOffset = min(offsetsByFile[path] ?? 0, currentSize)
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else {
            return []
        }
        defer { try? handle.close() }

        do {
            try handle.seek(toOffset: previousOffset)
            let data = try handle.readToEnd() ?? Data()
            offsetsByFile[path] = currentSize
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else {
                return []
            }

            return text
                .split(separator: "\n")
                .flatMap { parseLine(String($0)) }
        } catch {
            offsetsByFile[path] = currentSize
            return []
        }
    }

    private func parseLine(_ line: String) -> [CodexFileEvent] {
        guard let data = line.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        let timestamp = parseTimestamp(from: jsonObject["timestamp"] as? String)
        guard let type = jsonObject["type"] as? String,
              let payload = jsonObject["payload"] as? [String: Any] else {
            return []
        }

        switch type {
        case "event_msg":
            return parseEventMessage(payload: payload, timestamp: timestamp)
        case "response_item":
            return parseResponseItem(payload: payload, timestamp: timestamp)
        default:
            return []
        }
    }

    private func parseEventMessage(payload: [String: Any], timestamp: Date) -> [CodexFileEvent] {
        guard let payloadType = payload["type"] as? String else {
            return []
        }

        switch payloadType {
        case "agent_message":
            return extractEvents(from: payload["message"], timestamp: timestamp, isModified: true)
        case "task_complete":
            return extractEvents(from: payload["last_agent_message"], timestamp: timestamp, isModified: true)
        default:
            return []
        }
    }

    private func parseResponseItem(payload: [String: Any], timestamp: Date) -> [CodexFileEvent] {
        guard let payloadType = payload["type"] as? String else {
            return []
        }

        switch payloadType {
        case "function_call":
            return extractEvents(from: payload["arguments"], timestamp: timestamp, isModified: true)
        case "function_call_output":
            return extractEvents(from: payload["output"], timestamp: timestamp, isModified: true)
        default:
            return []
        }
    }

    private func extractEvents(from value: Any?, timestamp: Date, isModified: Bool) -> [CodexFileEvent] {
        let strings = flattenStrings(from: value)
        var paths: Set<String> = []
        for string in strings {
            for path in extractPaths(from: string) {
                paths.insert(path)
            }
        }

        return paths.map { CodexFileEvent(path: $0, referencedAt: timestamp, isModified: isModified) }
    }

    private func flattenStrings(from value: Any?) -> [String] {
        switch value {
        case let string as String:
            return [string]
        case let array as [Any]:
            return array.flatMap { flattenStrings(from: $0) }
        case let dictionary as [String: Any]:
            return dictionary.values.flatMap { flattenStrings(from: $0) }
        default:
            return []
        }
    }

    private func extractPaths(from text: String) -> [String] {
        outputPathExtractor.paths(in: text)
    }

    private func parseTimestamp(from value: String?) -> Date {
        guard let value else { return Date() }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? Date()
    }
}

private struct OutputPathExtractor {
    private let absolutePathRegex = try? NSRegularExpression(
        pattern: #"(?:(?<=^)|(?<=[\s\(\[\{<"']))(/(?:Users|tmp|private|var|Volumes|Applications)/[^\s\]\[\)\}"'`<>,]+)"#
    )
    private let fileURLRegex = try? NSRegularExpression(pattern: #"file:///[^\s\]\[\)\}"'`<>,]+"#)

    func paths(in text: String) -> [String] {
        var results: Set<String> = []

        if let absolutePathRegex {
            let range = NSRange(text.startIndex..., in: text)
            for match in absolutePathRegex.matches(in: text, range: range) {
                guard match.numberOfRanges > 1,
                      let captureRange = Range(match.range(at: 1), in: text) else {
                    continue
                }
                if let cleaned = normalizePath(String(text[captureRange])) {
                    results.insert(cleaned)
                }
            }
        }

        if let fileURLRegex {
            let range = NSRange(text.startIndex..., in: text)
            for match in fileURLRegex.matches(in: text, range: range) {
                guard let captureRange = Range(match.range, in: text) else { continue }
                let raw = String(text[captureRange])
                if let url = URL(string: raw), url.isFileURL,
                   let cleaned = normalizePath(url.path) {
                    results.insert(cleaned)
                }
            }
        }

        return Array(results)
    }

    private func normalizePath(_ raw: String) -> String? {
        let cleaned = raw
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
            .replacingOccurrences(of: "\\", with: "")
        guard cleaned.hasPrefix("/"),
              !cleaned.hasSuffix("/"),
              !cleaned.contains("\n"),
              !cleaned.hasPrefix("//") else {
            return nil
        }
        return cleaned
    }
}
