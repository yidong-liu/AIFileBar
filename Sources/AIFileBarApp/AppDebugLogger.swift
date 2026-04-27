import Foundation

enum AppDebugLogger {
    enum Level: String {
        case info = "INFO"
        case warning = "WARN"
        case error = "ERROR"
    }

    private static let logURL = URL(fileURLWithPath: NSString(string: "~/Library/Logs/AIFileBar/app-debug.log").expandingTildeInPath)
    private static let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let writer = LogFileWriter(url: logURL, maximumBytes: 1_048_576)

    static func info(_ message: String) {
        log(level: .info, message: message)
    }

    static func warning(_ message: String) {
        log(level: .warning, message: message)
    }

    static func error(_ message: String) {
        log(level: .error, message: message)
    }

    static func reset() {
        writer.reset()
    }

    private static func log(level: Level, message: String) {
        let line = "[\(formatter.string(from: Date()))] [\(level.rawValue)] \(message)\n"
        writer.append(line)
    }
}

private final class LogFileWriter {
    private let url: URL
    private let maximumBytes: UInt64
    private let queue: DispatchQueue

    init(url: URL, maximumBytes: UInt64) {
        self.url = url
        self.maximumBytes = maximumBytes
        self.queue = DispatchQueue(label: "AIFileBar.LogFileWriter", qos: .utility)
    }

    func reset() {
        queue.async {
            let fileManager = FileManager.default
            let directoryURL = self.url.deletingLastPathComponent()
            try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try? Data().write(to: self.url, options: .atomic)
        }
    }

    func append(_ line: String) {
        queue.async {
            let fileManager = FileManager.default
            let directoryURL = self.url.deletingLastPathComponent()
            try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

            guard let data = line.data(using: .utf8) else { return }
            self.truncateIfNeeded(fileManager: fileManager, incomingBytes: UInt64(data.count))

            if fileManager.fileExists(atPath: self.url.path),
               let handle = try? FileHandle(forWritingTo: self.url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
                return
            }

            try? data.write(to: self.url, options: .atomic)
        }
    }

    private func truncateIfNeeded(fileManager: FileManager, incomingBytes: UInt64) {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let fileSize = attributes[.size] as? NSNumber else {
            return
        }

        let nextSize = fileSize.uint64Value + incomingBytes
        guard nextSize > maximumBytes else { return }

        let keepBytes = min(maximumBytes / 2, fileSize.uint64Value)
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            try? Data().write(to: url, options: .atomic)
            return
        }

        defer { try? handle.close() }

        let offset = max(0, Int64(fileSize.uint64Value - keepBytes))
        try? handle.seek(toOffset: UInt64(offset))
        let tailData = try? handle.readToEnd()
        try? (tailData ?? Data()).write(to: url, options: .atomic)
    }
}
