import XCTest
@testable import AIFileBarApp

@MainActor
final class FileWatchStoreTimeFilterTests: XCTestCase {
    func testReferencedTimeFilterUsesReferencedAtRange() {
        let store = FileWatchStore(startServices: false)
        store.fileListeningSettings = FileListeningSettings(monitoredRootsText: "/tmp", ignoredRootsText: "", ignoreEmptyDirectories: false)
        let matching = makeFile(
            path: "/tmp/referenced-match.swift",
            referencedAt: date(2026, 4, 20, 10),
            modifiedEventAt: date(2026, 4, 10, 10)
        )
        let outside = makeFile(
            path: "/tmp/referenced-outside.swift",
            referencedAt: date(2026, 4, 25, 10),
            modifiedEventAt: date(2026, 4, 20, 10)
        )

        store.files = [outside, matching]
        store.timeFilter = TimeFilterSettings(
            isEnabled: true,
            field: .referencedAt,
            startDate: date(2026, 4, 20, 0),
            endDate: date(2026, 4, 20, 23)
        )

        XCTAssertEqual(store.filteredFiles.map(\.id), [matching.id])
    }

    func testModifiedTimeFilterUsesLastModifiedEventAtInsteadOfFileSystemModifiedAt() {
        let store = FileWatchStore(startServices: false)
        store.fileListeningSettings = FileListeningSettings(monitoredRootsText: "/tmp", ignoredRootsText: "", ignoreEmptyDirectories: false)
        let matching = makeFile(
            path: "/tmp/modified-match.swift",
            fileSystemModifiedAt: date(2026, 4, 2, 9),
            referencedAt: date(2026, 4, 25, 10),
            modifiedEventAt: date(2026, 4, 20, 12)
        )
        let outside = makeFile(
            path: "/tmp/modified-outside.swift",
            fileSystemModifiedAt: date(2026, 4, 20, 9),
            referencedAt: date(2026, 4, 25, 11),
            modifiedEventAt: date(2026, 4, 22, 12)
        )

        store.files = [outside, matching]
        store.timeFilter = TimeFilterSettings(
            isEnabled: true,
            field: .modifiedAt,
            startDate: date(2026, 4, 20, 0),
            endDate: date(2026, 4, 20, 23)
        )

        XCTAssertEqual(store.filteredFiles.map(\.id), [matching.id])
    }

    func testModifiedTimeFilterExcludesFilesWithoutModifiedEvent() {
        let store = FileWatchStore(startServices: false)
        store.fileListeningSettings = FileListeningSettings(monitoredRootsText: "/tmp", ignoredRootsText: "", ignoreEmptyDirectories: false)
        let noModifiedEvent = makeFile(
            path: "/tmp/no-modified-event.swift",
            referencedAt: date(2026, 4, 20, 10),
            modifiedEventAt: nil
        )

        store.files = [noModifiedEvent]
        store.timeFilter = TimeFilterSettings(
            isEnabled: true,
            field: .modifiedAt,
            startDate: date(2026, 4, 20, 0),
            endDate: date(2026, 4, 20, 23)
        )

        XCTAssertTrue(store.filteredFiles.isEmpty)
    }

    private func makeFile(
        path: String,
        fileSystemModifiedAt: Date = Date(timeIntervalSince1970: 0),
        referencedAt: Date,
        modifiedEventAt: Date?
    ) -> FileRecord {
        FileRecord(
            id: path,
            path: path,
            fileName: URL(fileURLWithPath: path).lastPathComponent,
            folderName: URL(fileURLWithPath: path).deletingLastPathComponent().lastPathComponent,
            modifiedAt: fileSystemModifiedAt,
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

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        return components.date ?? Date(timeIntervalSince1970: 0)
    }
}
