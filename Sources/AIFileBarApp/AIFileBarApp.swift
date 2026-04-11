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
        NSApplication.shared.setActivationPolicy(.regular)
        configureMainWindow()
        configureStatusItem()
        statusItem?.isVisible = true
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func showMainWindow(_ sender: Any?) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .aiFileBarOpenFiles, object: nil)
    }

    @objc private func openSettings(_ sender: Any?) {
        NSApplication.shared.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .aiFileBarOpenSystemSettings, object: nil)
    }

    @objc private func quitApp(_ sender: Any?) {
        NSApplication.shared.terminate(nil)
    }

    private func configureMainWindow() {
        let contentView = MenuBarRootView()
            .environmentObject(appStore)
            .frame(width: 860, height: 620)

        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 860, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "AIFileBar"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentViewController = hostingController
        self.mainWindow = window
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = ""
            button.imagePosition = .imageOnly
            button.image = menuBarImage(unreadCount: appStore.unreadFilesCount)
            button.toolTip = menuBarTooltip()
            button.appearsDisabled = false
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

    private func menuBarTooltip() -> String {
        let compactStatus = appStore.statusText
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return compactStatus.isEmpty ? "AIFileBar" : "AIFileBar · \(compactStatus)"
    }

    private func menuBarImage(unreadCount: Int) -> NSImage {
        let size = NSSize(width: 44, height: 18)
        let image = NSImage(size: size)
        image.isTemplate = false

        image.lockFocus()

        let textParagraph = NSMutableParagraphStyle()
        textParagraph.alignment = .center
        let textRect = NSRect(x: 0.0, y: 1.8, width: 31, height: 14)
        let textAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 13.2, weight: .bold),
            .foregroundColor: NSColor.white,
            .paragraphStyle: textParagraph,
            .kern: 0.9
        ]
        "AIF".draw(in: textRect, withAttributes: textAttributes)

        if unreadCount > 0 {
            let badgeValue = unreadCount > 99 ? "99+" : "\(unreadCount)"
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: badgeValue.count > 2 ? 7.0 : 8.0, weight: .bold),
                .foregroundColor: NSColor.white,
                .paragraphStyle: paragraph
            ]
            let badgeTextRect = NSRect(x: 30.0, y: 0.9, width: 12.5, height: 8.5)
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
