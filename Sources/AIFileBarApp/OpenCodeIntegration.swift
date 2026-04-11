import Foundation

enum OpenCodeConnectionState: String, Codable {
    case disabled
    case discovering
    case connecting
    case listening
    case reconnecting
    case error
}

struct OpenCodeIntegration: Codable, Equatable {
    var isEnabled: Bool
    var endpointOverride: String
    var discoveredEndpoint: String
    var connectionState: OpenCodeConnectionState
    var maxRecentFiles: Int
    var lastErrorMessage: String
    var lastEventAt: Date?

    init(
        isEnabled: Bool = true,
        endpointOverride: String = "",
        discoveredEndpoint: String = "",
        connectionState: OpenCodeConnectionState = .discovering,
        maxRecentFiles: Int = 60,
        lastErrorMessage: String = "",
        lastEventAt: Date? = nil
    ) {
        self.isEnabled = isEnabled
        self.endpointOverride = endpointOverride
        self.discoveredEndpoint = discoveredEndpoint
        self.connectionState = connectionState
        self.maxRecentFiles = maxRecentFiles
        self.lastErrorMessage = lastErrorMessage
        self.lastEventAt = lastEventAt
    }
}

struct TimeFilterSettings: Codable, Equatable {
    var isEnabled: Bool
    var field: TimeFilterField
    var startDate: Date
    var endDate: Date

    init(
        isEnabled: Bool = false,
        field: TimeFilterField = .referencedAt,
        startDate: Date = Date(),
        endDate: Date = Date()
    ) {
        self.isEnabled = isEnabled
        self.field = field
        self.startDate = startDate
        self.endDate = endDate
    }

    var range: ClosedRange<Date>? {
        guard isEnabled else { return nil }

        let calendar = Calendar.current
        let lowerDate = min(startDate, endDate)
        let upperDate = max(startDate, endDate)
        let lowerDayStart = calendar.startOfDay(for: lowerDate)
        let upperDayStart = calendar.startOfDay(for: upperDate)

        guard let end = calendar.date(byAdding: DateComponents(day: 1, second: -1), to: upperDayStart) else {
            return nil
        }

        return lowerDayStart...max(lowerDayStart, end)
    }

    var summaryText: String {
        guard let range else { return "全部时间" }
        return "\(field.title)：\(range.lowerBound.formatted(date: .abbreviated, time: .omitted)) - \(range.upperBound.formatted(date: .abbreviated, time: .omitted))"
    }
}

extension OpenCodeIntegration {
    var effectiveEndpointText: String {
        let trimmedOverride = endpointOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedOverride.isEmpty {
            return trimmedOverride
        }

        if !discoveredEndpoint.isEmpty {
            return discoveredEndpoint
        }

        return "未发现"
    }

    var connectionSummary: String {
        switch connectionState {
        case .disabled:
            return "OpenCode 已禁用"
        case .discovering:
            return "正在发现 OpenCode 服务"
        case .connecting:
            return "正在连接 OpenCode"
        case .listening:
            return "正在监听 OpenCode 事件"
        case .reconnecting:
            return "正在重连 OpenCode"
        case .error:
            return lastErrorMessage.isEmpty ? "OpenCode 连接异常" : "OpenCode 异常：\(lastErrorMessage)"
        }
    }
}
