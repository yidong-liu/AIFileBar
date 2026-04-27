import XCTest
@testable import AIFileBarApp

final class FileTimelineSectionTests: XCTestCase {
    func testBuildGroupsFilesByDayAndSortsLatestActivityFirst() {
        let records = [
            makeFile(
                path: "/tmp/alpha.swift",
                referencedAt: Date(timeIntervalSince1970: 1_700_100_000),
                modifiedEventAt: Date(timeIntervalSince1970: 1_700_100_200)
            ),
            makeFile(
                path: "/tmp/beta.swift",
                referencedAt: Date(timeIntervalSince1970: 1_700_100_100),
                modifiedEventAt: nil
            ),
            makeFile(
                path: "/tmp/gamma.swift",
                referencedAt: Date(timeIntervalSince1970: 1_700_000_100),
                modifiedEventAt: nil
            )
        ]

        let sections = FileTimelineSection.build(from: records, calendar: Calendar(identifier: .gregorian))

        XCTAssertEqual(sections.count, 2)
        XCTAssertEqual(sections[0].items.map(\.file.fileName), ["alpha.swift", "beta.swift"])
        XCTAssertEqual(sections[1].items.map(\.file.fileName), ["gamma.swift"])
        XCTAssertTrue(sections[0].date > sections[1].date)
        XCTAssertEqual(sections[0].items[0].activityAt, Date(timeIntervalSince1970: 1_700_100_200))
        XCTAssertEqual(sections[0].items[1].activityAt, Date(timeIntervalSince1970: 1_700_100_100))
    }

    func testBuildFallsBackToReferencedTimeWhenNoModifiedEventExists() {
        let record = makeFile(
            path: "/tmp/report.md",
            referencedAt: Date(timeIntervalSince1970: 1_700_200_000),
            modifiedEventAt: nil
        )

        let sections = FileTimelineSection.build(from: [record], calendar: Calendar(identifier: .gregorian))

        XCTAssertEqual(sections.count, 1)
        XCTAssertEqual(sections[0].items.count, 1)
        XCTAssertEqual(sections[0].items[0].activityAt, record.lastReferencedAt)
    }

    func testRelativeTitlePrefersTodayYesterdayAndEarlierBuckets() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let earlier = calendar.date(byAdding: .day, value: -4, to: today)!

        XCTAssertEqual(FileTimelineSection.relativeTitle(for: today, now: now, calendar: calendar, isEnglish: false), "今天")
        XCTAssertEqual(FileTimelineSection.relativeTitle(for: yesterday, now: now, calendar: calendar, isEnglish: false), "昨天")
        XCTAssertEqual(FileTimelineSection.relativeTitle(for: earlier, now: now, calendar: calendar, isEnglish: false), "更早")

        XCTAssertEqual(FileTimelineSection.relativeTitle(for: today, now: now, calendar: calendar, isEnglish: true), "Today")
        XCTAssertEqual(FileTimelineSection.relativeTitle(for: yesterday, now: now, calendar: calendar, isEnglish: true), "Yesterday")
        XCTAssertEqual(FileTimelineSection.relativeTitle(for: earlier, now: now, calendar: calendar, isEnglish: true), "Earlier")
    }

    func testBuildUsesRelativeTitleForTodaySection() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let sameDayRecord = makeFile(
            path: "/tmp/today.swift",
            referencedAt: now,
            modifiedEventAt: nil
        )

        let sections = FileTimelineSection.build(
            from: [sameDayRecord],
            now: now,
            calendar: calendar,
            isEnglish: false
        )

        XCTAssertEqual(sections.first?.title, "今天")
    }

    private func makeFile(path: String, referencedAt: Date, modifiedEventAt: Date?) -> FileRecord {
        FileRecord(
            id: path,
            path: path,
            fileName: URL(fileURLWithPath: path).lastPathComponent,
            folderName: URL(fileURLWithPath: path).deletingLastPathComponent().lastPathComponent,
            modifiedAt: Date(timeIntervalSince1970: 1_699_999_000),
            lastReferencedAt: referencedAt,
            fileSize: 128,
            sourceName: "OpenCode",
            isModified: modifiedEventAt != nil,
            lastModifiedEventAt: modifiedEventAt,
            isImage: false,
            isText: true,
            isRead: false
        )
    }
}
