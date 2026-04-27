import AppKit
import Combine
import SwiftUI

extension Notification.Name {
    static let aiFileBarOpenFiles = Notification.Name("aiFileBarOpenFiles")
    static let aiFileBarOpenSystemSettings = Notification.Name("aiFileBarOpenSystemSettings")
}

@MainActor
private let appStore = FileWatchStore()

@MainActor
final class AIFileBarAppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusCancellable: AnyCancellable?
    private var filesCancellable: AnyCancellable?
    private var searchCancellable: AnyCancellable?
    private var timeFilterCancellable: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDebugLogger.reset()
        AppDebugLogger.info("app_launch_started")
        guard SingleInstanceGuard.shared.acquireOrNotifyExisting(activate: { [weak self] in
            AppDebugLogger.info("single_instance_activate_existing")
            self?.showMainWindow(nil)
        }) else {
            AppDebugLogger.warning("single_instance_rejected_new_process")
            NSApplication.shared.terminate(nil)
            return
        }

        NSApplication.shared.setActivationPolicy(.regular)
        AppDebugLogger.info("activation_policy_set_regular")
        configureApplicationIcon()
        configureMainWindow()
        configureStatusItem()
        statusItem?.isVisible = true
        AppDebugLogger.info("status_item_visible=true")
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
        AppDebugLogger.info("main_window_presented visible=\(mainWindow?.isVisible == true)")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func showMainWindow(_ sender: Any?) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
        AppDebugLogger.info("show_main_window visible=\(mainWindow?.isVisible == true)")
        NotificationCenter.default.post(name: .aiFileBarOpenFiles, object: nil)
    }

    @objc private func openSettings(_ sender: Any?) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
        AppDebugLogger.info("open_settings visible=\(mainWindow?.isVisible == true)")
        NotificationCenter.default.post(name: .aiFileBarOpenSystemSettings, object: nil)
    }

    @objc private func quitApp(_ sender: Any?) {
        AppDebugLogger.info("quit_app_requested")
        NSApplication.shared.terminate(nil)
    }

    private func configureMainWindow() {
        let contentView = MenuBarRootView()
            .environmentObject(appStore)
            .frame(minWidth: 1320, minHeight: 760)

        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1320, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "AIFileBar"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentViewController = hostingController
        self.mainWindow = window
        AppDebugLogger.info("main_window_configured frame=\(Int(window.frame.width))x\(Int(window.frame.height))")
    }

    private func configureApplicationIcon() {
        guard let iconURL = Bundle.module.url(forResource: "AppIcon", withExtension: "png"),
              let icon = NSImage(contentsOf: iconURL) else {
            AppDebugLogger.error("app_icon_missing")
            return
        }
        icon.size = NSSize(width: 1024, height: 1024)
        NSApplication.shared.applicationIconImage = icon
        AppDebugLogger.info("app_icon_loaded path=\(iconURL.path)")
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = ""
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyDown
            button.image = configuredMenuBarBaseImage()
            button.image = menuBarImage(unreadCount: appStore.unreadFilesCount)
            button.toolTip = menuBarTooltip()
            button.appearsDisabled = false
            AppDebugLogger.info("status_item_button_configured hasImage=\(button.image != nil)")
        } else {
            AppDebugLogger.error("status_item_button_missing")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "打开 AIFileBar", action: #selector(showMainWindow(_:)), keyEquivalent: "o"))
        menu.addItem(NSMenuItem(title: "设置", action: #selector(openSettings(_:)), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp(_:)), keyEquivalent: "q"))

        for menuItem in menu.items {
            menuItem.target = self
        }

        item.menu = menu
        self.statusItem = item
        AppDebugLogger.info("status_item_menu_configured items=\(menu.items.count)")
        observeStatusItemState()
    }

    private func observeStatusItemState() {
        statusCancellable = appStore.$statusText
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusItemAppearance()
            }
        filesCancellable = appStore.$files
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusItemAppearance()
            }
        searchCancellable = appStore.$searchText
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusItemAppearance()
            }
        timeFilterCancellable = appStore.$timeFilter
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshStatusItemAppearance()
            }
        refreshStatusItemAppearance()
    }

    private func refreshStatusItemAppearance() {
        statusItem?.button?.title = ""
        statusItem?.button?.image = menuBarImage(unreadCount: appStore.unreadFilesCount)
        statusItem?.button?.toolTip = menuBarTooltip()
    }

    private func configuredMenuBarBaseImage() -> NSImage? {
        guard let iconURL = Bundle.module.url(forResource: "MenuBarIconTemplate", withExtension: "png"),
              let icon = NSImage(contentsOf: iconURL) else {
            return nil
        }
        icon.isTemplate = true
        icon.size = NSSize(width: 18, height: 18)
        return icon
    }

    private func menuBarTooltip() -> String {
        let compactStatus = appStore.statusText
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return compactStatus.isEmpty ? "AIFileBar" : "AIFileBar · \(compactStatus)"
    }

    private func menuBarImage(unreadCount: Int) -> NSImage {
        if unreadCount == 0, let baseIcon = configuredMenuBarBaseImage() {
            return baseIcon
        }

        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size)
        image.isTemplate = false

        image.lockFocus()

        let iconColor = NSColor.white
        let folderPath = NSBezierPath()
        folderPath.lineWidth = 1.7
        folderPath.lineJoinStyle = .round
        folderPath.lineCapStyle = .round
        folderPath.move(to: NSPoint(x: 2.0, y: 4.8))
        folderPath.line(to: NSPoint(x: 2.0, y: 12.4))
        folderPath.curve(to: NSPoint(x: 4.2, y: 14.2), controlPoint1: NSPoint(x: 2.0, y: 13.6), controlPoint2: NSPoint(x: 2.8, y: 14.2))
        folderPath.line(to: NSPoint(x: 8.0, y: 14.2))
        folderPath.curve(to: NSPoint(x: 9.8, y: 15.6), controlPoint1: NSPoint(x: 8.8, y: 14.2), controlPoint2: NSPoint(x: 9.1, y: 15.6))
        folderPath.line(to: NSPoint(x: 12.7, y: 15.6))
        folderPath.curve(to: NSPoint(x: 15.0, y: 13.9), controlPoint1: NSPoint(x: 13.9, y: 15.6), controlPoint2: NSPoint(x: 14.7, y: 15.0))
        folderPath.line(to: NSPoint(x: 18.0, y: 13.9))
        folderPath.curve(to: NSPoint(x: 20.0, y: 12.0), controlPoint1: NSPoint(x: 19.1, y: 13.9), controlPoint2: NSPoint(x: 20.0, y: 13.0))
        folderPath.line(to: NSPoint(x: 20.0, y: 4.8))
        folderPath.curve(to: NSPoint(x: 18.0, y: 2.8), controlPoint1: NSPoint(x: 20.0, y: 3.7), controlPoint2: NSPoint(x: 19.1, y: 2.8))
        folderPath.line(to: NSPoint(x: 4.0, y: 2.8))
        folderPath.curve(to: NSPoint(x: 2.0, y: 4.8), controlPoint1: NSPoint(x: 2.9, y: 2.8), controlPoint2: NSPoint(x: 2.0, y: 3.7))
        iconColor.setStroke()
        folderPath.stroke()

        let tabPath = NSBezierPath(roundedRect: NSRect(x: 4.1, y: 11.0, width: 6.8, height: 2.6), xRadius: 1.1, yRadius: 1.1)
        iconColor.withAlphaComponent(0.95).setFill()
        tabPath.fill()

        if unreadCount > 0 {
            let badgeValue = unreadCount > 99 ? "99+" : "\(unreadCount)"
            let badgeRect = NSRect(x: 13.2, y: 0.6, width: 8.2, height: 8.2)
            let badgePath = NSBezierPath(ovalIn: badgeRect)
            iconColor.setFill()
            badgePath.fill()

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: badgeValue.count > 2 ? 5.5 : 6.3, weight: .bold),
                .foregroundColor: NSColor.black,
                .paragraphStyle: paragraph
            ]
            let badgeTextRect = NSRect(x: 13.2, y: 1.3, width: 8.2, height: 6.0)
            badgeValue.draw(in: badgeTextRect, withAttributes: attributes)
        }

        image.unlockFocus()
        return image
    }
}

@main
struct AIFileBarApp: App {
    @NSApplicationDelegateAdaptor(AIFileBarAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appStore)
                .frame(width: 640, height: 460)
        }
    }
}
