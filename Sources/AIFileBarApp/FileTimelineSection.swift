import Foundation

struct FileTimelineItem: Identifiable, Hashable {
    let file: FileRecord
    let activityAt: Date

    var id: String { file.id }
}

struct FileTimelineSection: Identifiable, Hashable {
    let date: Date
    let title: String
    let subtitle: String
    let items: [FileTimelineItem]

    var id: Date { date }

    static func build(
        from files: [FileRecord],
        now: Date = Date(),
        calendar: Calendar = .current,
        isEnglish: Bool = false
    ) -> [FileTimelineSection] {
        let timelineItems = files
            .map { FileTimelineItem(file: $0, activityAt: $0.timelineActivityAt) }
            .sorted { lhs, rhs in
                if lhs.activityAt != rhs.activityAt {
                    return lhs.activityAt > rhs.activityAt
                }
                return lhs.file.fileName.localizedCaseInsensitiveCompare(rhs.file.fileName) == .orderedAscending
            }

        let grouped = Dictionary(grouping: timelineItems) { item in
            calendar.startOfDay(for: item.activityAt)
        }

        return grouped
            .map { date, items in
                FileTimelineSection(
                    date: date,
                    title: relativeTitle(for: date, now: now, calendar: calendar, isEnglish: isEnglish),
                    subtitle: absoluteSubtitle(for: date, isEnglish: isEnglish),
                    items: items.sorted { lhs, rhs in
                        if lhs.activityAt != rhs.activityAt {
                            return lhs.activityAt > rhs.activityAt
                        }
                        return lhs.file.fileName.localizedCaseInsensitiveCompare(rhs.file.fileName) == .orderedAscending
                    }
                )
            }
            .sorted { $0.date > $1.date }
    }

    static func relativeTitle(for date: Date, now: Date = Date(), calendar: Calendar = .current, isEnglish: Bool = false) -> String {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: date)

        if calendar.isDate(target, inSameDayAs: today) {
            return isEnglish ? "Today" : "今天"
        }

        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           calendar.isDate(target, inSameDayAs: yesterday) {
            return isEnglish ? "Yesterday" : "昨天"
        }

        return isEnglish ? "Earlier" : "更早"
    }

    static func absoluteSubtitle(for date: Date, isEnglish: Bool = false) -> String {
        date.formatted(
            .dateTime
                .year()
                .month()
                .day()
                .weekday(isEnglish ? .wide : .abbreviated)
        )
    }
}
