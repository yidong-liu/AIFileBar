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
            AppDebugLogger.info("single_instance_lock_already_owned")
            return true
        }

        let lockURL = lockFileURL()
        let parentDirectory = lockURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: parentDirectory, withIntermediateDirectories: true)

        let descriptor = open(lockURL.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            AppDebugLogger.error("single_instance_lock_open_failed path=\(lockURL.path)")
            return true
        }

        if flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            AppDebugLogger.warning("single_instance_lock_held_by_other path=\(lockURL.path)")
            close(descriptor)
            DistributedNotificationCenter.default().post(name: notificationName, object: nil)
            return false
        }

        lockFileDescriptor = descriptor
        AppDebugLogger.info("single_instance_lock_acquired path=\(lockURL.path)")
        observer = DistributedNotificationCenter.default().addObserver(forName: notificationName, object: nil, queue: .main) { _ in
            AppDebugLogger.info("single_instance_activation_notification_received")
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
