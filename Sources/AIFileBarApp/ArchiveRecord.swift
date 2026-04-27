import Foundation

struct ArchiveRecord: Codable, Identifiable, Hashable {
    enum ArchiveReason: String, Codable, CaseIterable, Identifiable {
        case stopListening
        case stopSelected
        case clearAll

        var id: String { rawValue }

        var reasonTextChinese: String {
            switch self {
            case .stopListening:
                return "单个停止"
            case .stopSelected:
                return "批量停止"
            case .clearAll:
                return "清空监听"
            }
        }

        var reasonTextEnglish: String {
            switch self {
            case .stopListening:
                return "Single Stop"
            case .stopSelected:
                return "Batch Stop"
            case .clearAll:
                return "Clear All"
            }
        }
    }

    let id: String
    let file: FileRecord
    let archivedAt: Date
    let reason: ArchiveReason

    init(file: FileRecord, archivedAt: Date = Date(), reason: ArchiveReason) {
        self.id = file.id + "#" + String(Int(archivedAt.timeIntervalSince1970))
        self.file = file
        self.archivedAt = archivedAt
        self.reason = reason
    }
}

extension ArchiveRecord {
    var activityAt: Date {
        max(archivedAt, file.timelineActivityAt)
    }

    var archivedDayText: String {
        archivedAt.formatted(date: .abbreviated, time: .omitted)
    }

    var archivedTimeText: String {
        archivedAt.formatted(date: .omitted, time: .shortened)
    }

    var reasonTextChinese: String {
        reason.reasonTextChinese
    }

    var reasonTextEnglish: String {
        reason.reasonTextEnglish
    }
}
