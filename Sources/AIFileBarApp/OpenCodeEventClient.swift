import Foundation

enum OpenCodeStreamEvent {
    case connected(URL)
    case fileReference(path: String, referencedAt: Date, isModified: Bool)
}

enum OpenCodeDebugLogger {
    private static let logURL = URL(fileURLWithPath: NSString(string: "~/Library/Logs/AIFileBar/opencode-events.log").expandingTildeInPath)
    private static let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static func log(_ message: String) {
        let fileManager = FileManager.default
        let directoryURL = logURL.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let line = "[\(formatter.string(from: Date()))] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }

        if fileManager.fileExists(atPath: logURL.path) {
            if let handle = try? FileHandle(forWritingTo: logURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                return
            }
        }

        try? data.write(to: logURL, options: .atomic)
    }
}

final class StreamDebugState {
    private(set) var loggedLineCount = 0

    func shouldLogLine() -> Bool {
        guard loggedLineCount < 80 else { return false }
        loggedLineCount += 1
        return true
    }
}

struct OpenCodeServerConnection {
    let baseURL: URL
    let authorizationHeader: String?
}

enum OpenCodeEventClientError: LocalizedError {
    case invalidBaseURL(String)
    case invalidResponse
    case badStatus(Int)
    case streamEnded
    case discoveryFailed

    var errorDescription: String? {
        switch self {
        case let .invalidBaseURL(value):
            return "无效的 OpenCode 地址：\(value)"
        case .invalidResponse:
            return "OpenCode 返回了无效响应"
        case let .badStatus(code):
            return "OpenCode 返回状态码 \(code)"
        case .streamEnded:
            return "OpenCode 事件流已结束"
        case .discoveryFailed:
            return "未能自动发现 OpenCode 服务地址"
        }
    }
}

struct OpenCodeEventClient {
    private let outputPathExtractor = OutputPathExtractor()

    func stream(from connection: OpenCodeServerConnection, onEvent: @escaping @Sendable (OpenCodeStreamEvent) -> Void) async throws {
        let paths = ["/global/event", "/event"]

        try await withThrowingTaskGroup(of: StreamTermination.self) { group in
            for path in paths {
                group.addTask {
                    do {
                        try await self.stream(path: path, from: connection, onEvent: onEvent)
                        return .ended
                    } catch let error as OpenCodeEventClientError {
                        if case .badStatus(404) = error {
                            return .unsupportedEndpoint
                        }

                        return .failed(error)
                    } catch {
                        return .failed(error)
                    }
                }
            }

            var unsupportedPathCount = 0
            while let termination = try await group.next() {
                switch termination {
                case .unsupportedEndpoint:
                    unsupportedPathCount += 1
                    if unsupportedPathCount == paths.count {
                        throw OpenCodeEventClientError.discoveryFailed
                    }

                case let .failed(error):
                    group.cancelAll()
                    throw error

                case .ended:
                    group.cancelAll()
                    throw OpenCodeEventClientError.streamEnded
                }
            }

            throw OpenCodeEventClientError.streamEnded
        }
    }

    private func stream(path: String, from connection: OpenCodeServerConnection, onEvent: @escaping @Sendable (OpenCodeStreamEvent) -> Void) async throws {
        let baseURL = connection.baseURL
        let debugState = StreamDebugState()
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        components?.path = path
        components?.query = nil

        guard let eventURL = components?.url else {
            throw OpenCodeEventClientError.invalidBaseURL(baseURL.absoluteString)
        }

        var request = URLRequest(url: eventURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 0
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if let authorizationHeader = connection.authorizationHeader {
            request.setValue(authorizationHeader, forHTTPHeaderField: "Authorization")
        }

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OpenCodeEventClientError.invalidResponse
        }
        guard httpResponse.statusCode == 200 else {
            throw OpenCodeEventClientError.badStatus(httpResponse.statusCode)
        }

        OpenCodeDebugLogger.log("connected path=\(path) baseURL=\(baseURL.absoluteString)")

        onEvent(.connected(baseURL))

        var currentEventName: String?
        var dataLines: [String] = []

        for try await line in bytes.lines {
            if Task.isCancelled {
                return
            }

            let normalizedLine = line.trimmingCharacters(in: .newlines)
            if debugState.shouldLogLine() {
                OpenCodeDebugLogger.log("stream_line path=\(path) value=\(normalizedLine.isEmpty ? "<EMPTY>" : normalizedLine)")
            }

            if normalizedLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if let parsed = parsePayload(eventName: currentEventName, dataLines: dataLines) {
                    onEvent(parsed)
                }
                currentEventName = nil
                dataLines.removeAll(keepingCapacity: true)
                continue
            }

            if normalizedLine.hasPrefix(":") {
                continue
            }

            if normalizedLine.hasPrefix("event:") {
                currentEventName = String(normalizedLine.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                continue
            }

            if normalizedLine.hasPrefix("data:") {
                let value = String(normalizedLine.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                dataLines.append(value)

                if let parsed = parsePayload(eventName: currentEventName, dataLines: dataLines) {
                    onEvent(parsed)
                }
                currentEventName = nil
                dataLines.removeAll(keepingCapacity: true)
            }
        }

        if let parsed = parsePayload(eventName: currentEventName, dataLines: dataLines) {
            onEvent(parsed)
        }

        throw OpenCodeEventClientError.streamEnded
    }

    private func parsePayload(eventName: String?, dataLines: [String]) -> OpenCodeStreamEvent? {
        guard !dataLines.isEmpty else { return nil }
        let data = dataLines.joined(separator: "\n")

        guard let payload = data.data(using: .utf8) else {
            return nil
        }

        let decoder = JSONDecoder()
        let event: OpenCodeEventEnvelope?
        if let wrapped = try? decoder.decode(OpenCodeGlobalEventEnvelope.self, from: payload) {
            event = wrapped.payload
        } else {
            event = try? decoder.decode(OpenCodeEventEnvelope.self, from: payload)
        }

        guard let event else {
            OpenCodeDebugLogger.log("decode_failed payload=\(data)")
            return nil
        }

        let resolvedEventName = eventName ?? event.type
        OpenCodeDebugLogger.log("event type=\(resolvedEventName) payload=\(data)")
        switch resolvedEventName {
        case "message.part.updated":
            guard let part = event.properties.part else {
                return nil
            }

            if let filePath = part.filePath {
                OpenCodeDebugLogger.log("parsed fileReference source=message.part.updated path=\(filePath)")
                return .fileReference(path: filePath, referencedAt: part.referencedAt, isModified: part.isModified)
            }

            if let filePath = part.patchFilePath {
                OpenCodeDebugLogger.log("parsed fileReference source=message.part.updated.patch_input path=\(filePath)")
                return .fileReference(path: filePath, referencedAt: part.referencedAt, isModified: true)
            }

            if let outputPath = outputPathExtractor.firstPath(in: part.outputText) {
                OpenCodeDebugLogger.log("parsed fileReference source=message.part.updated.output path=\(outputPath)")
                return .fileReference(path: outputPath, referencedAt: part.referencedAt, isModified: part.isModified)
            }

            if let part = event.properties.part {
                OpenCodeDebugLogger.log("message.part.updated ignored partType=\(part.type)")
            }
            return nil

        case "file.edited":
            guard let filePath = event.properties.file else {
                if let part = event.properties.part {
                    OpenCodeDebugLogger.log("file.edited missing file partType=\(part.type)")
                }
                return nil
            }
            OpenCodeDebugLogger.log("parsed fileReference source=file.edited path=\(filePath)")
            return .fileReference(path: filePath, referencedAt: Date(), isModified: true)

        case "message.updated":
            guard let diffPath = event.properties.info?.summary?.diffs.first?.file else {
                OpenCodeDebugLogger.log("message.updated ignored noDiffs")
                return nil
            }
            OpenCodeDebugLogger.log("parsed fileReference source=message.updated path=\(diffPath)")
            return .fileReference(path: diffPath, referencedAt: Date(), isModified: true)

        default:
            return nil
        }
    }
}

private enum StreamTermination {
    case unsupportedEndpoint
    case ended
    case failed(Error)
}

private struct OpenCodeGlobalEventEnvelope: Decodable {
    let directory: String?
    let payload: OpenCodeEventEnvelope
}

private struct OpenCodeEventEnvelope: Decodable {
    let type: String
    let properties: Properties

    struct Properties: Decodable {
        let part: PartPayload?
        let file: String?
        let info: MessageInfoPayload?
    }
}

private struct MessageInfoPayload: Decodable {
    let summary: MessageSummaryPayload?
}

private struct MessageSummaryPayload: Decodable {
    let diffs: [FileDiffPayload]
}

private struct FileDiffPayload: Decodable {
    let file: String
}

private struct PartPayload: Decodable {
    let type: String
    let tool: String?
    let source: FileSourcePayload?
    let url: String?
    let state: ToolStatePayload?
    let files: [String]?

    var filePath: String? {
        if type == "file" {
            if let sourcePath = source?.filePath {
                return sourcePath
            }

            if let url, let fileURL = URL(string: url), fileURL.isFileURL {
                return fileURL.path
            }
        }

        if type == "tool", let attachments = state?.attachments {
            for attachment in attachments {
                if let path = attachment.filePath {
                    return path
                }
            }
        }

        if type == "tool", let metadataFiles = state?.metadata?.files {
            for metadataFile in metadataFiles {
                if let path = metadataFile.filePath, !path.isEmpty {
                    return path
                }
            }
        }

        if type == "patch", let patchPath = files?.first {
            return patchPath
        }

        return nil
    }

    var patchFilePath: String? {
        guard type == "tool", tool == "apply_patch",
              let patchText = state?.input?.patchText else {
            return nil
        }

        for line in patchText.components(separatedBy: .newlines) {
            if line.hasPrefix("*** Update File: ") {
                return String(line.dropFirst("*** Update File: ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if line.hasPrefix("*** Add File: ") {
                return String(line.dropFirst("*** Add File: ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        return nil
    }

    var outputText: String {
        var components: [String] = []

        if let output = state?.output, !output.isEmpty {
            components.append(output)
        }
        if let title = state?.title, !title.isEmpty {
            components.append(title)
        }
        if let metadataPreview = state?.metadata?.preview, !metadataPreview.isEmpty {
            components.append(metadataPreview)
        }

        return components.joined(separator: "\n")
    }

    var isModified: Bool {
        if type == "patch" {
            return true
        }

        if type == "tool", tool == "apply_patch" {
            return true
        }

        if let metadataFiles = state?.metadata?.files, !metadataFiles.isEmpty {
            return true
        }

        return false
    }

    var referencedAt: Date {
        if let timestamp = state?.time?.end ?? state?.time?.start {
            return Date(timeIntervalSince1970: timestamp / 1000)
        }

        return Date()
    }
}

private struct FileSourcePayload: Decodable {
    let type: String
    let path: String?

    var filePath: String? {
        guard type == "file" || type == "symbol" else { return nil }
        return path
    }
}

private struct ToolStatePayload: Decodable {
    let attachments: [AttachmentPayload]?
    let metadata: ToolMetadataPayload?
    let input: ToolInputPayload?
    let time: TimePayload?
    let output: String?
    let title: String?
}

private struct ToolMetadataPayload: Decodable {
    let files: [ToolMetadataFilePayload]?
    let preview: String?
}

private struct ToolMetadataFilePayload: Decodable {
    let filePath: String?
}

private struct ToolInputPayload: Decodable {
    let patchText: String?
}

private struct TimePayload: Decodable {
    let start: Double?
    let end: Double?
}

private struct AttachmentPayload: Decodable {
    let type: String?
    let source: FileSourcePayload?
    let url: String?

    var filePath: String? {
        if let sourcePath = source?.filePath {
            return sourcePath
        }

        guard let type, type == "file",
              let url,
              let fileURL = URL(string: url),
              fileURL.isFileURL else {
            return nil
        }

        return fileURL.path
    }
}

enum OpenCodeEndpointDiscovery {
    private static let logDirectory = NSString(string: "~/.local/share/opencode/log").expandingTildeInPath

    static func discoverConnection(override: String) throws -> OpenCodeServerConnection {
        let trimmedOverride = override.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedOverride.isEmpty {
            guard let url = URL(string: trimmedOverride) else {
                throw OpenCodeEventClientError.invalidBaseURL(trimmedOverride)
            }
            return OpenCodeServerConnection(baseURL: url, authorizationHeader: nil)
        }

        if let activeServer = discoverActiveDesktopServer() {
            return activeServer
        }

        let fallbackURL = try discoverURLFromLogs()
        return OpenCodeServerConnection(baseURL: fallbackURL, authorizationHeader: nil)
    }

    private static func discoverActiveDesktopServer() -> OpenCodeServerConnection? {
        guard let processOutput = runProcess(
            executableURL: URL(fileURLWithPath: "/bin/ps"),
            arguments: ["ax", "-o", "pid=,command="]
        ) else {
            return nil
        }

        let candidateLines = processOutput
            .components(separatedBy: .newlines)
            .filter { line in
                line.contains("opencode-cli")
                    && line.contains(" serve ")
                    && line.contains("--hostname")
                    && line.contains("--port")
            }

        for line in candidateLines.reversed() {
            guard let pid = line.captureFirstGroup(pattern: #"^\s*([0-9]+)\s+"#),
                  let hostname = line.captureFirstGroup(pattern: #"--hostname\s+([^\s]+)"#),
                  let port = line.captureFirstGroup(pattern: #"--port\s+([0-9]+)"#),
                  let baseURL = URL(string: "http://\(hostname):\(port)") else {
                continue
            }

            let environmentOutput = runProcess(
                executableURL: URL(fileURLWithPath: "/bin/ps"),
                arguments: ["eww", "-p", pid]
            )
            let authorizationHeader = environmentOutput.flatMap(makeAuthorizationHeader(from:))
            return OpenCodeServerConnection(baseURL: baseURL, authorizationHeader: authorizationHeader)
        }

        return nil
    }

    private static func makeAuthorizationHeader(from processEnvironmentText: String) -> String? {
        guard let username = processEnvironmentText.captureFirstGroup(pattern: #"OPENCODE_SERVER_USERNAME=([^\s]+)"#),
              let password = processEnvironmentText.captureFirstGroup(pattern: #"OPENCODE_SERVER_PASSWORD=([^\s]+)"#) else {
            return nil
        }

        let token = Data("\(username):\(password)".utf8).base64EncodedString()
        return "Basic \(token)"
    }

    private static func discoverURLFromLogs() throws -> URL {

        let fileManager = FileManager.default
        let logURL = URL(fileURLWithPath: logDirectory)
        guard let logFiles = try? fileManager.contentsOfDirectory(
            at: logURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            throw OpenCodeEventClientError.discoveryFailed
        }

        let latestLog = logFiles
            .filter { $0.pathExtension == "log" }
            .sorted {
                let left = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let right = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return left > right
            }
            .first

        guard let latestLog,
              let text = try? String(contentsOf: latestLog, encoding: .utf8) else {
            throw OpenCodeEventClientError.discoveryFailed
        }

        for line in text.components(separatedBy: .newlines).reversed() {
            if let serverURL = line.captureFirstGroup(pattern: #"service=server url=(http://[^\s]+)"#),
               let url = URL(string: serverURL),
               var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                components.path = ""
                components.query = nil
                if let baseURL = components.url {
                    return baseURL
                }
            }

            let hostname = line.captureFirstGroup(pattern: #"--hostname","([^"]+)"#)
            let port = line.captureFirstGroup(pattern: #"--port","([0-9]+)"#)
            if let hostname, let port, let url = URL(string: "http://\(hostname):\(port)") {
                return url
            }
        }

        throw OpenCodeEventClientError.discoveryFailed
    }

    private static func runProcess(executableURL: URL, arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments

        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return nil
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }
}

private extension String {
    func captureFirstGroup(pattern: String) -> String? {
        guard let expression = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }

        let range = NSRange(startIndex..., in: self)
        guard let match = expression.firstMatch(in: self, range: range),
              match.numberOfRanges > 1,
              let captureRange = Range(match.range(at: 1), in: self) else {
            return nil
        }

        return String(self[captureRange])
    }
}

private struct OutputPathExtractor {
    private let absolutePathRegex = try? NSRegularExpression(
        pattern: #"(?:(?<=^)|(?<=[\s\(\[\{<"']))(/(?:Users|tmp|private|var|Volumes|Applications)/[^\s\]\[\)\}"'`<>,]+)"#
    )
    private let fileURLRegex = try? NSRegularExpression(pattern: #"file:///[^\s\]\[\)\}"'`<>,]+"#)

    func firstPath(in text: String) -> String? {
        for path in paths(in: text) {
            return path
        }
        return nil
    }

    func paths(in text: String) -> [String] {
        guard !text.isEmpty else { return [] }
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
