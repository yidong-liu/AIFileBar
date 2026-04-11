import AppKit
import Darwin
import Foundation

@MainActor
final class SingleInstanceGuard {
    static let shared = SingleInstanceGuard()

    private let notificationName = Notification.Name("aiFileBar.activateExistingInstance")
    private var lockFileDescriptor: Int32 = -1
    private var observer: NSObjectProtocol?

    private init() {}

    func acquireOrNotifyExisting(activate: @escaping @MainActor () -> Void) -> Bool {
        if lockFileDescriptor >= 0 {
            return true
        }

        let lockURL = lockFileURL()
        let parentDirectory = lockURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: parentDirectory, withIntermediateDirectories: true)

        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            return true
        }

        if flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            close(descriptor)
            DistributedNotificationCenter.default().post(name: notificationName, object: nil)
            return false
        }

        lockFileDescriptor = descriptor
        observer = DistributedNotificationCenter.default().addObserver(forName: notificationName, object: nil, queue: .main) { _ in
            Task { @MainActor in
                activate()
            }
        }
        return true
    }

    deinit {
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        if lockFileDescriptor >= 0 {
            flock(lockFileDescriptor, LOCK_UN)
            close(lockFileDescriptor)
        }
    }

    private func lockFileURL() -> URL {
        let supportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)
        return supportDirectory
            .appendingPathComponent("AIFileBar", isDirectory: true)
            .appendingPathComponent("instance.lock")
    }
}
