import Foundation

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case chinese
    case english

    var id: String { rawValue }
}

enum PreferredEditor: String, Codable, CaseIterable, Identifiable {
    case systemDefault
    case visualStudioCode
    case cursor
    case zed
    case xcode
    case windsurf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .systemDefault:
            return "系统默认"
        case .visualStudioCode:
            return "Visual Studio Code"
        case .cursor:
            return "Cursor"
        case .zed:
            return "Zed"
        case .xcode:
            return "Xcode"
        case .windsurf:
            return "Windsurf"
        }
    }

    func localizedTitle(isEnglish: Bool) -> String {
        switch self {
        case .systemDefault:
            return isEnglish ? "System Default" : "系统默认"
        case .visualStudioCode:
            return "Visual Studio Code"
        case .cursor:
            return "Cursor"
        case .zed:
            return "Zed"
        case .xcode:
            return "Xcode"
        case .windsurf:
            return "Windsurf"
        }
    }

    var applicationName: String? {
        switch self {
        case .systemDefault:
            return nil
        case .visualStudioCode:
            return "Visual Studio Code"
        case .cursor:
            return "Cursor"
        case .zed:
            return "Zed"
        case .xcode:
            return "Xcode"
        case .windsurf:
            return "Windsurf"
        }
    }
}

struct AppSystemSettings: Codable, Equatable {
    var preferredEditor: PreferredEditor
    var listeningPortsText: String
    var theme: AppTheme
    var language: AppLanguage
    var automaticallyChecksForUpdates: Bool

    init(
        preferredEditor: PreferredEditor = .systemDefault,
        listeningPortsText: String = "55133, 55222, 50605",
        theme: AppTheme = .system,
        language: AppLanguage = .chinese,
        automaticallyChecksForUpdates: Bool = true
    ) {
        self.preferredEditor = preferredEditor
        self.listeningPortsText = listeningPortsText
        self.theme = theme
        self.language = language
        self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
    }
}

struct FileListeningSettings: Codable, Equatable {
    var monitoredRootsText: String
    var ignoredRootsText: String
    var ignoreEmptyDirectories: Bool

    init(
        monitoredRootsText: String = Self.defaultMonitoredRootsText,
        ignoredRootsText: String = "",
        ignoreEmptyDirectories: Bool = true
    ) {
        self.monitoredRootsText = monitoredRootsText
        self.ignoredRootsText = ignoredRootsText
        self.ignoreEmptyDirectories = ignoreEmptyDirectories
    }
}

struct AppConfigurationFile: Codable, Equatable {
    var systemSettings: AppSystemSettings
    var fileListeningSettings: FileListeningSettings

    init(
        systemSettings: AppSystemSettings = AppSystemSettings(),
        fileListeningSettings: FileListeningSettings = FileListeningSettings()
    ) {
        self.systemSettings = systemSettings
        self.fileListeningSettings = fileListeningSettings
    }
}

extension AppSystemSettings {
    var colorSchemePreference: String {
        switch theme {
        case .system:
            return "system"
        case .light:
            return "light"
        case .dark:
            return "dark"
        }
    }

    var listeningPorts: [Int] {
        listeningPortsText
            .split(separator: ",")
            .compactMap { fragment in
                Int(fragment.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            .filter { (1...65535).contains($0) }
    }

    var listeningPortsSummary: String {
        let ports = listeningPorts
        if ports.isEmpty {
            return "未配置"
        }
        return ports.map(String.init).joined(separator: ", ")
    }
}

extension AppTheme {
    var colorScheme: String? {
        switch self {
        case .system:
            return nil
        case .light:
            return "light"
        case .dark:
            return "dark"
        }
    }
}

extension FileListeningSettings {
    static var defaultMonitoredRootsText: String {
        let homeDirectory = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            homeDirectory + "/Desktop",
            homeDirectory + "/Documents",
            homeDirectory + "/Downloads"
        ]

        let existingDirectories = candidates.filter {
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: $0, isDirectory: &isDirectory) && isDirectory.boolValue
        }

        if existingDirectories.isEmpty {
            return homeDirectory
        }

        return existingDirectories.joined(separator: "\n")
    }

    var needsDefaultRootsMigration: Bool {
        let normalized = monitoredRootsText
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let legacyDefaults = [
            NSString(string: "~/workspace").expandingTildeInPath,
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("workspace").path,
            "/Users/liuyidong/workspace"
        ]
        return legacyDefaults.contains(normalized)
    }

    var monitoredRoots: [String] {
        normalizedDirectories(from: monitoredRootsText)
    }

    var ignoredRoots: [String] {
        normalizedDirectories(from: ignoredRootsText)
    }

    var monitoredRootsSummary: String {
        monitoredRoots.isEmpty ? "未配置" : monitoredRoots.joined(separator: ", ")
    }

    var ignoredRootsSummary: String {
        ignoredRoots.isEmpty ? "未配置" : ignoredRoots.joined(separator: ", ")
    }

    private func normalizedDirectories(from text: String) -> [String] {
        text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { NSString(string: $0).expandingTildeInPath }
    }
}

enum TimeFilterField: String, Codable, CaseIterable, Identifiable {
    case referencedAt
    case modifiedAt

    var id: String { rawValue }

    var title: String {
        switch self {
        case .referencedAt:
            return "引用时间"
        case .modifiedAt:
            return "修改时间"
        }
    }
}
