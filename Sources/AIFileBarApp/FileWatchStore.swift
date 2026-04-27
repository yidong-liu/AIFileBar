import AppKit
import Foundation

@MainActor
final class FileWatchStore: NSObject, ObservableObject {
    @Published var integration: OpenCodeIntegration
    @Published var systemSettings: AppSystemSettings
    @Published var fileListeningSettings: FileListeningSettings
    @Published var timeFilter = TimeFilterSettings()
    @Published var files: [FileRecord] = []
    @Published var archivedFiles: [ArchiveRecord] = []
    @Published var selectedFileIDs: Set<String> = []
    @Published var focusedFileID: String? = nil
    @Published var searchText = ""
    @Published var statusText = "准备连接 OpenCode 和 Codex"
    @Published var codexStatusText = "正在等待 Codex 会话"
    @Published var configurationStatusText = ""
    @Published var updateCheckStatusText = "尚未检查更新"
    @Published var latestReleaseName = ""
    @Published var latestReleaseURL: URL?
    @Published var isCheckingForUpdates = false

    private let userDefaults = UserDefaults.standard
    private let integrationKey = "ai-file-bar.opencode.integration"
    private let systemSettingsKey = "ai-file-bar.system.settings"
    private let fileListeningSettingsKey = "ai-file-bar.file-listening.settings"
    private let timeFilterKey = "ai-file-bar.time-filter"
    private let filesKey = "ai-file-bar.opencode.files"
    private let archivedFilesKey = "ai-file-bar.archived.files"
    private let eventClient = OpenCodeEventClient()
    private let codexWatcher = CodexSessionWatcher()
    private var streamTask: Task<Void, Never>?
    private var codexTask: Task<Void, Never>?
    private var streamTaskID = UUID()
    private var openCodeWorktreePathAliases: [String: String] = [:]

    init(startServices: Bool = true) {
        let persistedConfiguration = Self.loadPersistedConfiguration()

        if let data = userDefaults.data(forKey: integrationKey),
           let saved = try? JSONDecoder().decode(OpenCodeIntegration.self, from: data) {
            integration = saved
        } else {
            integration = OpenCodeIntegration()
        }

        if let persistedConfiguration {
            systemSettings = persistedConfiguration.systemSettings
        } else if let data = userDefaults.data(forKey: systemSettingsKey),
                  let saved = try? JSONDecoder().decode(AppSystemSettings.self, from: data) {
            systemSettings = saved
        } else {
            systemSettings = AppSystemSettings()
        }

        let resolvedFileListeningSettings: FileListeningSettings
        let loadedFileListeningSettingsFromConfigurationFile: Bool
        if let persistedConfiguration {
            resolvedFileListeningSettings = persistedConfiguration.fileListeningSettings
            loadedFileListeningSettingsFromConfigurationFile = true
        } else if let data = userDefaults.data(forKey: fileListeningSettingsKey),
                  let saved = try? JSONDecoder().decode(FileListeningSettings.self, from: data) {
            resolvedFileListeningSettings = saved
            loadedFileListeningSettingsFromConfigurationFile = false
        } else {
            resolvedFileListeningSettings = FileListeningSettings()
            loadedFileListeningSettingsFromConfigurationFile = false
        }

        if let data = userDefaults.data(forKey: timeFilterKey),
           let saved = try? JSONDecoder().decode(TimeFilterSettings.self, from: data) {
            timeFilter = saved
        }

        if let data = userDefaults.data(forKey: filesKey),
           let saved = try? JSONDecoder().decode([FileRecord].self, from: data) {
            files = saved
        }

        if let data = userDefaults.data(forKey: archivedFilesKey),
           let saved = try? JSONDecoder().decode([ArchiveRecord].self, from: data) {
            archivedFiles = saved.sorted { $0.activityAt > $1.activityAt }
        }

        // Only migrate legacy UserDefaults values. A settings.json value is explicit user config
        // and must not be rewritten back to the app defaults on launch.
        if !loadedFileListeningSettingsFromConfigurationFile,
           resolvedFileListeningSettings.needsDefaultRootsMigration {
            let migratedSettings = FileListeningSettings(
                monitoredRootsText: FileListeningSettings.defaultMonitoredRootsText,
                ignoredRootsText: resolvedFileListeningSettings.ignoredRootsText,
                ignoreEmptyDirectories: resolvedFileListeningSettings.ignoreEmptyDirectories
            )
            fileListeningSettings = migratedSettings
            if let data = try? JSONEncoder().encode(migratedSettings) {
                userDefaults.set(data, forKey: fileListeningSettingsKey)
            }
        } else {
            fileListeningSettings = resolvedFileListeningSettings
        }

        super.init()
        persistSystemSettings()
        persistFileListeningSettings()
        sanitizeTimeFilterIfNeeded()
        OpenCodeDebugLogger.log("store_init enabled=\(integration.isEnabled) override=\(integration.endpointOverride) startServices=\(startServices)")
        guard startServices else { return }
        refreshStream(reason: "init")
        startCodexWatcherIfNeeded()
        if systemSettings.automaticallyChecksForUpdates {
            Task {
                await checkForUpdates(userInitiated: false)
            }
        }
    }

    deinit {
        streamTask?.cancel()
        codexTask?.cancel()
    }

    var filteredFiles: [FileRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase
        return files.filter { file in
            let matchesRoots = shouldAcceptFile(at: file.path)
            let matchesQuery = query.isEmpty
                || file.fileName.localizedLowercase.contains(query)
                || file.path.localizedLowercase.contains(query)
                || file.sourceName.localizedLowercase.contains(query)
            let matchesTime = matchesTimeFilter(file)
            return matchesRoots && matchesQuery && matchesTime
        }
    }

    var selectedFiles: [FileRecord] {
        files.filter { selectedFileIDs.contains($0.id) }
    }

    var filteredTree: [FileTreeNode] {
        FileTreeNode.build(from: filteredFiles)
    }

    var timelineSections: [FileTimelineSection] {
        FileTimelineSection.build(from: filteredFiles, isEnglish: isEnglish)
    }

    var dashboardSearchQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase
    }

    var filteredArchivedFiles: [ArchiveRecord] {
        let query = dashboardSearchQuery
        return archivedFiles.filter { record in
            query.isEmpty
                || record.file.fileName.localizedLowercase.contains(query)
                || record.file.path.localizedLowercase.contains(query)
                || record.file.sourceName.localizedLowercase.contains(query)
                || record.reason.rawValue.localizedLowercase.contains(query)
        }
    }

    var archivedFilesCountText: String {
        "\(archivedFiles.count)"
    }

    var archiveInsights: [String] {
        let records = filteredArchivedFiles
        guard !records.isEmpty else {
            return isEnglish
                ? ["No archived file data yet. Stop listening to a file to build the dashboard."]
                : ["暂时还没有归档数据。对任意文件执行“停止监听”后，这里会开始形成统计图表。"]
        }

        let topSource = Dictionary(grouping: records, by: { $0.file.sourceName })
            .mapValues(\.count)
            .max { lhs, rhs in lhs.value < rhs.value }
        let modifiedRatio = Double(records.filter { $0.file.isModified }.count) / Double(max(records.count, 1))
        let recentCount = records.filter { Calendar.current.isDate($0.archivedAt, inSameDayAs: Date()) }.count

        var insights: [String] = []
        if let topSource {
            insights.append(isEnglish
                ? "Primary archive source: \(topSource.key) (\(topSource.value) files)."
                : "当前归档主来源是 \(topSource.key)，累计 \(topSource.value) 个文件。")
        }
        insights.append(isEnglish
            ? "Modified files account for \(Int(modifiedRatio * 100))% of archived history."
            : "归档历史中约 \(Int(modifiedRatio * 100))% 属于 AI 实际修改过的文件。")
        insights.append(isEnglish
            ? "\(recentCount) files were archived today."
            : "今天已有 \(recentCount) 个文件进入归档统计池。")
        return insights
    }

    var endpointText: String {
        integration.effectiveEndpointText
    }

    var listeningCountText: String {
        "文件 \(files.count)"
    }

    var filteredFilesCount: Int {
        filteredFiles.count
    }

    var debugVisibleStateSummary: String {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let timeFilterText = timeFilter.isEnabled
            ? "on:\(timeFilter.field.rawValue)"
            : "off"
        let monitoredRoots = fileListeningSettings.monitoredRoots
        let rootsPreview = monitoredRoots.prefix(2).joined(separator: ",")
        let rootsText = rootsPreview.isEmpty ? "none" : rootsPreview
        let queryText = query.isEmpty ? "<empty>" : query
        return "all=\(files.count) visible=\(filteredFilesCount) modified=\(modifiedFilesCount) search=\(queryText) time=\(timeFilterText) roots=\(rootsText)"
    }

    var modifiedFilesCount: Int {
        files.filter(\.isModified).count
    }

    var modifiedFilesCountText: String {
        "\(modifiedFilesCount)"
    }

    var unreadFilesCount: Int {
        filteredFiles.filter { !$0.isRead }.count
    }

    var sourceSummaryText: String {
        let sourceNames = Set(files.map(\.sourceName))
        if sourceNames.isEmpty {
            return "来源：OpenCode / Codex"
        }
        return "来源：\(sourceNames.sorted().joined(separator: " / "))"
    }

    var selectionCountText: String {
        selectedFileIDs.isEmpty ? "未选择" : "已选择 \(selectedFileIDs.count) 项"
    }

    var timeFilterSummaryText: String {
        timeFilter.summaryText
    }

    var preferredEditorSummaryText: String {
        systemSettings.preferredEditor.localizedTitle(isEnglish: isEnglish)
    }

    var isEnglish: Bool {
        systemSettings.language == .english
    }

    var listeningPortsSummaryText: String {
        systemSettings.listeningPortsSummary
    }

    var monitoredRootsSummaryText: String {
        fileListeningSettings.monitoredRootsSummary
    }

    var ignoredRootsSummaryText: String {
        fileListeningSettings.ignoredRootsSummary
    }

    var configurationFilePath: String {
        configurationFileURL().path
    }

    var appVersionText: String {
        AppRuntimeInfo.displayVersion
    }

    func refresh() {
        refreshStream(forceReconnect: true, reason: "manual_refresh")
    }

    func setIntegrationEnabled(_ isEnabled: Bool) {
        guard integration.isEnabled != isEnabled else { return }
        integration.isEnabled = isEnabled
        persistIntegration()
        refreshStream(forceReconnect: true, reason: "toggle_enabled")
    }

    func updateEndpointOverride(_ value: String) {
        integration.endpointOverride = value.trimmingCharacters(in: .whitespacesAndNewlines)
        persistIntegration()
    }

    func updateMaxRecentFiles(_ value: Int) {
        integration.maxRecentFiles = value
        files = Array(files.sorted(by: fileSortComparator).prefix(value))
        persistIntegration()
        persistFiles()
        updateStatusText()
    }

    func clearError() {
        integration.lastErrorMessage = ""
        if integration.connectionState == .error {
            integration.connectionState = .discovering
        }
        persistIntegration()
    }

    func open(_ file: FileRecord) {
        markAsRead(file)
        let fileURL = URL(fileURLWithPath: file.path)
        if let applicationName = systemSettings.preferredEditor.applicationName {
            let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier(for: systemSettings.preferredEditor))
                ?? URL(fileURLWithPath: "/Applications/\(applicationName).app")
            if FileManager.default.fileExists(atPath: appURL.path) {
                NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
                return
            }
        }
        NSWorkspace.shared.open(fileURL)
    }

    func reveal(_ file: FileRecord) {
        markAsRead(file)
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: file.path)])
    }

    func copyPath(_ file: FileRecord) {
        markAsRead(file)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(file.path, forType: .string)
    }

    func quickLook(_ file: FileRecord) {
        markAsRead(file)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
        process.arguments = ["-p", file.path]
        try? process.run()
    }

    func updateTimeFilterEnabled(_ isEnabled: Bool) {
        var updated = timeFilter
        updated.isEnabled = isEnabled
        timeFilter = updated
        persistTimeFilter()
    }

    func updateTimeFilterField(_ field: TimeFilterField) {
        var updated = timeFilter
        updated.field = field
        updated.isEnabled = true
        timeFilter = updated
        persistTimeFilter()
    }

    func updateTimeFilterDate(_ date: Date) {
        var updated = timeFilter
        updated.startDate = date
        updated.endDate = date
        updated.isEnabled = true
        timeFilter = updated
        persistTimeFilter()
    }

    func updateTimeFilterStartDate(_ date: Date) {
        var updated = timeFilter
        updated.startDate = date
        updated.isEnabled = true
        timeFilter = updated
        persistTimeFilter()
    }

    func updateTimeFilterEndDate(_ date: Date) {
        var updated = timeFilter
        updated.endDate = date
        updated.isEnabled = true
        timeFilter = updated
        persistTimeFilter()
    }

    func clearTimeFilter() {
        timeFilter = TimeFilterSettings()
        persistTimeFilter()
    }

    func updatePreferredEditor(_ editor: PreferredEditor) {
        systemSettings.preferredEditor = editor
        persistSystemSettings()
    }

    func updateTheme(_ theme: AppTheme) {
        systemSettings.theme = theme
        persistSystemSettings()
    }

    func updateLanguage(_ language: AppLanguage) {
        systemSettings.language = language
        persistSystemSettings()
    }

    func updateListeningPorts(_ value: String) {
        systemSettings.listeningPortsText = value
        persistSystemSettings()
    }

    func updateAutomaticallyChecksForUpdates(_ value: Bool) {
        systemSettings.automaticallyChecksForUpdates = value
        persistSystemSettings()
        if value {
            Task {
                await checkForUpdates(userInitiated: false)
            }
        }
    }

    func updateMonitoredRoots(_ value: String) {
        fileListeningSettings.monitoredRootsText = value
        syncFocusedFileIfNeeded()
        persistFileListeningSettings()
    }

    func updateIgnoredRoots(_ value: String) {
        fileListeningSettings.ignoredRootsText = value
        syncFocusedFileIfNeeded()
        persistFileListeningSettings()
    }

    func updateIgnoreEmptyDirectories(_ value: Bool) {
        fileListeningSettings.ignoreEmptyDirectories = value
        persistFileListeningSettings()
    }

    func openConfigurationFile() {
        let url = configurationFileURL()
        ensureConfigurationFileExists(at: url)
        configurationStatusText = "已打开配置文件：\(url.lastPathComponent)"
        NSWorkspace.shared.open(url)
    }

    func exportConfigurationFile() {
        let sourceURL = configurationFileURL()
        ensureConfigurationFileExists(at: sourceURL)

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "AIFileBar.settings.json"

        guard panel.runModal() == .OK, let destinationURL = panel.url else { return }

        do {
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            configurationStatusText = "已导出配置文件到：\(destinationURL.lastPathComponent)"
        } catch {
            configurationStatusText = "导出失败：\(error.localizedDescription)"
        }
    }

    func importConfigurationFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK, let selectedURL = panel.url else { return }
        applyConfigurationFile(from: selectedURL)
    }

    func toggleSelection(for file: FileRecord) {
        if selectedFileIDs.contains(file.id) {
            selectedFileIDs.remove(file.id)
        } else {
            selectedFileIDs.insert(file.id)
            markAsRead(file)
        }
    }

    func focus(_ file: FileRecord) {
        focusedFileID = file.id
        selectedFileIDs.insert(file.id)
        markAsRead(file)
    }

    func markAllAsRead() {
        var changed = false
        files = files.map { file in
            guard !file.isRead else { return file }
            changed = true
            return updatedRecord(file) { $0.isRead = true }
        }
        if changed {
            persistFiles()
        }
    }

    func markFilteredFilesAsRead() {
        let visibleIDs = Set(filteredFiles.map(\.id))
        guard !visibleIDs.isEmpty else { return }

        var changed = false
        files = files.map { file in
            guard visibleIDs.contains(file.id), !file.isRead else { return file }
            changed = true
            return updatedRecord(file) { $0.isRead = true }
        }

        if changed {
            persistFiles()
        }
    }

    func markVisibleFilesAsRead() {
        markFilteredFilesAsRead()
    }

    func clearSelection() {
        selectedFileIDs.removeAll()
    }

    func stopListeningToSelectedFiles() {
        guard !selectedFileIDs.isEmpty else { return }
        let recordsToArchive = files.filter { selectedFileIDs.contains($0.id) }
        archive(recordsToArchive, reason: .stopSelected)
        files.removeAll { selectedFileIDs.contains($0.id) }
        selectedFileIDs.removeAll()
        syncFocusedFileIfNeeded()
        persistFiles()
        updateStatusText()
    }

    func stopListening(to file: FileRecord) {
        archive([file], reason: .stopListening)
        files.removeAll { $0.id == file.id }
        selectedFileIDs.remove(file.id)
        syncFocusedFileIfNeeded()
        persistFiles()
        updateStatusText()
    }

    func clearAllListeningFiles() {
        guard !files.isEmpty else { return }
        archive(files, reason: .clearAll)
        files.removeAll()
        selectedFileIDs.removeAll()
        focusedFileID = nil
        persistFiles()
        updateStatusText()
    }

    func reconnect(using endpointOverride: String) {
        let normalizedValue = endpointOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        let previousValue = integration.endpointOverride
        updateEndpointOverride(normalizedValue)
        let reason = previousValue == normalizedValue ? "settings_reconnect" : "settings_endpoint_changed"
        refreshStream(forceReconnect: true, reason: reason)
    }

    func checkForUpdates(userInitiated: Bool = true) async {
        if isCheckingForUpdates {
            if userInitiated {
                updateCheckStatusText = "正在检查更新，请稍候"
            }
            return
        }

        isCheckingForUpdates = true
        if userInitiated {
            updateCheckStatusText = "正在检查 GitHub Releases..."
        }

        defer {
            isCheckingForUpdates = false
        }

        do {
            let release = try await AppUpdateService.fetchLatestRelease()
            latestReleaseName = release.displayName
            latestReleaseURL = release.htmlURL

            if AppUpdateService.isRemoteVersionNewer(remote: release.normalizedVersion, local: AppRuntimeInfo.currentVersion) {
                updateCheckStatusText = "发现新版本：\(release.tagName)"
            } else {
                updateCheckStatusText = "当前已是最新版本：\(AppRuntimeInfo.currentVersion)"
            }
        } catch {
            let fallback = error.localizedDescription.isEmpty ? "检查更新失败" : error.localizedDescription
            updateCheckStatusText = userInitiated ? fallback : "自动检查更新失败：\(fallback)"
        }
    }

    func openReleasesPage() {
        let url = latestReleaseURL ?? AppRuntimeInfo.releasesPageURL
        NSWorkspace.shared.open(url)
    }

    private func refreshStream(forceReconnect: Bool = false, reason: String) {
        OpenCodeDebugLogger.log("refresh_stream forceReconnect=\(forceReconnect) enabled=\(integration.isEnabled) reason=\(reason)")
        if forceReconnect {
            streamTask?.cancel()
            streamTask = nil
            streamTaskID = UUID()
        }

        guard streamTask == nil else { return }

        guard integration.isEnabled else {
            integration.connectionState = .disabled
            updateStatusText()
            persistIntegration()
            OpenCodeDebugLogger.log("refresh_stream disabled reason=\(reason)")
            return
        }

        integration.connectionState = .discovering
        integration.lastErrorMessage = ""
        updateStatusText()
        persistIntegration()

        let eventClient = self.eventClient

        let currentTaskID = streamTaskID
        streamTask = Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            OpenCodeDebugLogger.log("stream_task_started reason=\(reason) taskID=\(currentTaskID.uuidString)")

            while !Task.isCancelled {
                do {
                    let endpointOverride = await MainActor.run {
                        self.integration.endpointOverride
                    }
                    OpenCodeDebugLogger.log("discover_connection override=\(endpointOverride)")

                    let connection = try OpenCodeEndpointDiscovery.discoverConnection(override: endpointOverride)
                    OpenCodeDebugLogger.log("discover_connection_success baseURL=\(connection.baseURL.absoluteString) auth=\(connection.authorizationHeader != nil)")
                    await MainActor.run {
                        self.integration.discoveredEndpoint = connection.baseURL.absoluteString
                        self.integration.connectionState = .connecting
                        self.integration.lastErrorMessage = ""
                        self.updateStatusText()
                        self.persistIntegration()
                    }

                    try await eventClient.stream(from: connection) { [weak self] event in
                        guard let self else { return }
                        Task { @MainActor in
                            self.handle(event)
                        }
                    }
                } catch is CancellationError {
                    OpenCodeDebugLogger.log("stream_task_cancelled taskID=\(currentTaskID.uuidString)")
                    break
                } catch {
                    if (error as NSError).localizedDescription == "cancelled" {
                        OpenCodeDebugLogger.log("stream_task_cancelled taskID=\(currentTaskID.uuidString)")
                        break
                    }

                    OpenCodeDebugLogger.log("stream_task_error taskID=\(currentTaskID.uuidString) error=\(error.localizedDescription)")
                    await MainActor.run {
                        guard self.integration.isEnabled else { return }
                        self.integration.connectionState = .reconnecting
                        self.integration.lastErrorMessage = error.localizedDescription
                        self.updateStatusText()
                        self.persistIntegration()
                    }

                    try? await Task.sleep(for: .seconds(3))
                }
            }

            await MainActor.run {
                if self.streamTaskID == currentTaskID {
                    self.streamTask = nil
                }
            }
            OpenCodeDebugLogger.log("stream_task_finished taskID=\(currentTaskID.uuidString)")
        }
    }

    private func handle(_ event: OpenCodeStreamEvent) {
        switch event {
        case let .connected(url):
            OpenCodeDebugLogger.log("handle_connected url=\(url.absoluteString)")
            integration.discoveredEndpoint = url.absoluteString
            integration.connectionState = .listening
            statusText = files.isEmpty ? "已连接 OpenCode，等待文件事件" : "已连接 OpenCode，已收集 \(files.count) 个文件"
            persistIntegration()

        case let .fileReferences(references):
            for reference in references {
                OpenCodeDebugLogger.log("handle_file_reference path=\(reference.path)")
                ingestFile(at: reference.path, referencedAt: reference.referencedAt, sourceName: "OpenCode", isModified: reference.isModified)
            }
        }
    }

    private func ingestFile(at path: String, referencedAt: Date, sourceName: String, isModified: Bool) {
        let expandedPath = NSString(string: path).expandingTildeInPath
        let url = URL(fileURLWithPath: expandedPath)
        var isDirectory: ObjCBool = false

        guard shouldAcceptFile(at: url.path) else {
            OpenCodeDebugLogger.log("ingest_file_skipped filtered path=\(url.path)")
            return
        }

        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue,
              let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else {
            OpenCodeDebugLogger.log("ingest_file_skipped missing_or_directory path=\(url.path)")
            return
        }

        let existingRecord = files.first { $0.id == url.path }
        let record = FileRecord(
            url: url,
            sourceName: sourceName,
            attributes: attributes,
            lastReferencedAt: referencedAt,
            isModified: isModified || (existingRecord?.isModified ?? false),
            lastModifiedEventAt: isModified ? referencedAt : existingRecord?.lastModifiedEventAt,
            isRead: false
        )
        files.removeAll { $0.id == record.id }
        selectedFileIDs.remove(record.id)
        files.append(record)
        files = Array(files.sorted(by: fileSortComparator).prefix(integration.maxRecentFiles))
        syncFocusedFileIfNeeded()

        integration.lastEventAt = referencedAt
        integration.connectionState = .listening
        integration.lastErrorMessage = ""
        if sourceName == "Codex" {
            codexStatusText = "Codex 已捕获文件事件"
        }
        updateStatusText()
        persistIntegration()
        persistFiles()
        OpenCodeDebugLogger.log("ingest_file_success path=\(url.path) total=\(files.count) visible=\(filteredFilesCount) modified=\(modifiedFilesCount)")
    }

    private func startCodexWatcherIfNeeded() {
        guard codexTask == nil else { return }
        let codexWatcher = self.codexWatcher

        codexTask = Task.detached(priority: .utility) { [weak self, codexWatcher] in
            guard let self else { return }
            while !Task.isCancelled {
                let events = codexWatcher.poll()
                if !events.isEmpty {
                    await MainActor.run {
                        for event in events {
                            self.ingestFile(
                                at: event.path,
                                referencedAt: event.referencedAt,
                                sourceName: "Codex",
                                isModified: event.isModified
                            )
                        }
                    }
                } else {
                    await MainActor.run {
                        if self.codexStatusText == "正在等待 Codex 会话" {
                            self.updateStatusText()
                        }
                    }
                }

                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func updateStatusText() {
        let openCodeText = integration.connectionSummary
        let fileText = files.isEmpty ? "等待文件事件" : "已收集 \(files.count) 个文件"
        statusText = "\(openCodeText) · Codex 监听中 · \(fileText)"
        OpenCodeDebugLogger.log("ui_state \(debugVisibleStateSummary)")
    }

    private func persistIntegration() {
        guard let data = try? JSONEncoder().encode(integration) else { return }
        userDefaults.set(data, forKey: integrationKey)
    }

    private func persistSystemSettings() {
        guard let data = try? JSONEncoder().encode(systemSettings) else { return }
        userDefaults.set(data, forKey: systemSettingsKey)
        persistConfigurationFile()
    }

    private func persistFileListeningSettings() {
        guard let data = try? JSONEncoder().encode(fileListeningSettings) else { return }
        userDefaults.set(data, forKey: fileListeningSettingsKey)
        persistConfigurationFile()
    }

    private func persistTimeFilter() {
        guard let data = try? JSONEncoder().encode(timeFilter) else { return }
        userDefaults.set(data, forKey: timeFilterKey)
    }

    private func persistFiles() {
        guard let data = try? JSONEncoder().encode(files) else { return }
        userDefaults.set(data, forKey: filesKey)
    }

    private func persistArchivedFiles() {
        guard let data = try? JSONEncoder().encode(archivedFiles) else { return }
        userDefaults.set(data, forKey: archivedFilesKey)
    }

    private func syncFocusedFileIfNeeded() {
        guard let focusedFileID else { return }
        guard filteredFiles.contains(where: { $0.id == focusedFileID }) else {
            self.focusedFileID = nil
            return
        }
    }

    private func archive(_ records: [FileRecord], reason: ArchiveRecord.ArchiveReason) {
        guard !records.isEmpty else { return }
        let newRecords = records.map { ArchiveRecord(file: $0, reason: reason) }
        archivedFiles = (newRecords + archivedFiles).sorted { $0.activityAt > $1.activityAt }
        persistArchivedFiles()
    }

    private var fileSortComparator: (FileRecord, FileRecord) -> Bool {
        { lhs, rhs in
            if lhs.modifiedAt != rhs.modifiedAt {
                return lhs.modifiedAt > rhs.modifiedAt
            }

            if lhs.lastReferencedAt != rhs.lastReferencedAt {
                return lhs.lastReferencedAt > rhs.lastReferencedAt
            }

            return lhs.fileName.localizedCaseInsensitiveCompare(rhs.fileName) == .orderedAscending
        }
    }

    private func matchesTimeFilter(_ file: FileRecord) -> Bool {
        guard let range = timeFilter.range else { return true }
        switch timeFilter.field {
        case .referencedAt:
            return range.contains(file.lastReferencedAt)
        case .modifiedAt:
            guard let modifiedEventAt = file.lastModifiedEventAt else {
                return false
            }
            return range.contains(modifiedEventAt)
        }
    }

    private func sanitizeTimeFilterIfNeeded() {
        guard timeFilter.isEnabled else { return }

        if timeFilter.field == .modifiedAt,
           !files.isEmpty,
           !files.contains(where: { $0.lastModifiedEventAt != nil }) {
            OpenCodeDebugLogger.log("time_filter_sanitized reason=no_modified_events fallback=disable_modified_filter")
            timeFilter = TimeFilterSettings()
            persistTimeFilter()
            return
        }

        let visibleFileCount = files.filter { file in
            let matchesRoots = shouldAcceptFile(at: file.path)
            let matchesTime = matchesTimeFilter(file)
            return matchesRoots && matchesTime
        }.count

        if !files.isEmpty, visibleFileCount == 0 {
            OpenCodeDebugLogger.log("time_filter_sanitized reason=no_visible_files fallback=disable_time_filter")
            timeFilter = TimeFilterSettings()
            persistTimeFilter()
        }
    }

    private func markAsRead(_ file: FileRecord) {
        var changed = false
        files = files.map { current in
            guard current.id == file.id, !current.isRead else { return current }
            changed = true
            return updatedRecord(current) { $0.isRead = true }
        }

        if changed {
            persistFiles()
        }
    }

    private func updatedRecord(_ file: FileRecord, update: (inout MutableFileRecord) -> Void) -> FileRecord {
        var mutable = MutableFileRecord(file)
        update(&mutable)
        return mutable.fileRecord
    }

    private struct MutableFileRecord {
        var id: String
        var path: String
        var fileName: String
        var folderName: String
        var modifiedAt: Date
        var lastReferencedAt: Date
        var fileSize: Int64
        var sourceName: String
        var isModified: Bool
        var lastModifiedEventAt: Date?
        var isImage: Bool
        var isText: Bool
        var isRead: Bool

        init(_ file: FileRecord) {
            id = file.id
            path = file.path
            fileName = file.fileName
            folderName = file.folderName
            modifiedAt = file.modifiedAt
            lastReferencedAt = file.lastReferencedAt
            fileSize = file.fileSize
            sourceName = file.sourceName
            isModified = file.isModified
            lastModifiedEventAt = file.lastModifiedEventAt
            isImage = file.isImage
            isText = file.isText
            isRead = file.isRead
        }

        var fileRecord: FileRecord {
            FileRecord(
                id: id,
                path: path,
                fileName: fileName,
                folderName: folderName,
                modifiedAt: modifiedAt,
                lastReferencedAt: lastReferencedAt,
                fileSize: fileSize,
                sourceName: sourceName,
                isModified: isModified,
                lastModifiedEventAt: lastModifiedEventAt,
                isImage: isImage,
                isText: isText,
                isRead: isRead
            )
        }
    }

    private func shouldAcceptFile(at path: String) -> Bool {
        let normalizedPath = URL(fileURLWithPath: path).standardizedFileURL.path
        let acceptancePaths = candidatePathsForAcceptance(for: normalizedPath)
        let monitoredRoots = fileListeningSettings.monitoredRoots
        let ignoredRoots = fileListeningSettings.ignoredRoots

        OpenCodeDebugLogger.log("acceptance_check path=\(normalizedPath) candidates=\(acceptancePaths.joined(separator: ",")) monitored=\(monitoredRoots.joined(separator: ",")) ignored=\(ignoredRoots.joined(separator: ","))")

        if !monitoredRoots.isEmpty,
           !monitoredRoots.contains(where: { root in
                let normalizedRoot = URL(fileURLWithPath: root).standardizedFileURL.path
                return acceptancePaths.contains(where: { isPath($0, within: normalizedRoot) })
            }) {
            OpenCodeDebugLogger.log("acceptance_rejected reason=outside_monitored_roots path=\(normalizedPath)")
            return false
        }

        if ignoredRoots.contains(where: { root in
            let normalizedRoot = URL(fileURLWithPath: root).standardizedFileURL.path
            return acceptancePaths.contains(where: { isPath($0, within: normalizedRoot) })
        }) {
            OpenCodeDebugLogger.log("acceptance_rejected reason=within_ignored_roots path=\(normalizedPath)")
            return false
        }

        if fileListeningSettings.ignoreEmptyDirectories,
           let attributes = try? FileManager.default.attributesOfItem(atPath: normalizedPath),
           let fileSize = attributes[.size] as? NSNumber,
           fileSize.intValue == 0 {
            OpenCodeDebugLogger.log("acceptance_rejected reason=empty_file path=\(normalizedPath)")
            return false
        }

        OpenCodeDebugLogger.log("acceptance_allowed path=\(normalizedPath)")
        return true
    }

    private func candidatePathsForAcceptance(for path: String) -> [String] {
        var paths = [path]
        if let aliasedPath = resolveOpenCodeWorktreeAlias(for: path), aliasedPath != path {
            OpenCodeDebugLogger.log("acceptance_path_alias original=\(path) alias=\(aliasedPath)")
            paths.append(aliasedPath)
        }
        return paths
    }

    private func resolveOpenCodeWorktreeAlias(for path: String) -> String? {
        let normalizedPath = URL(fileURLWithPath: path).standardizedFileURL.path
        let worktreeBasePath = NSString(string: "~/.local/share/opencode/worktree").expandingTildeInPath
        let worktreeBaseURL = URL(fileURLWithPath: worktreeBasePath, isDirectory: true).standardizedFileURL

        guard isPath(normalizedPath, within: worktreeBaseURL.path) else {
            return nil
        }

        OpenCodeDebugLogger.log("opencode_worktree_alias_lookup path=\(normalizedPath) base=\(worktreeBaseURL.path)")

        var currentURL = URL(fileURLWithPath: normalizedPath).deletingLastPathComponent().standardizedFileURL
        while isPath(currentURL.path, within: worktreeBaseURL.path) {
            let currentPath = currentURL.path
            if let cachedRepositoryRoot = openCodeWorktreePathAliases[currentPath] {
                OpenCodeDebugLogger.log("opencode_worktree_cache_hit worktree=\(currentPath) repo=\(cachedRepositoryRoot)")
                return aliasPath(normalizedPath, fromWorktreeRoot: currentPath, toRepositoryRoot: cachedRepositoryRoot)
            }

            let gitMetadataURL = currentURL.appendingPathComponent(".git")
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: gitMetadataURL.path, isDirectory: &isDirectory), !isDirectory.boolValue,
               let gitMetadata = try? String(contentsOf: gitMetadataURL, encoding: .utf8),
               let repositoryRoot = repositoryRootForOpenCodeWorktree(from: gitMetadata, worktreeRoot: currentPath) {
                openCodeWorktreePathAliases[currentPath] = repositoryRoot
                let aliasedPath = aliasPath(normalizedPath, fromWorktreeRoot: currentPath, toRepositoryRoot: repositoryRoot)
                OpenCodeDebugLogger.log("opencode_worktree_mapped worktree=\(currentPath) repo=\(repositoryRoot) mapped=\(aliasedPath ?? "<nil>")")
                return aliasedPath
            }

            if FileManager.default.fileExists(atPath: gitMetadataURL.path, isDirectory: &isDirectory) {
                OpenCodeDebugLogger.log("opencode_worktree_git_probe worktree=\(currentPath) gitPath=\(gitMetadataURL.path) isDirectory=\(isDirectory.boolValue)")
            }

            let parentURL = currentURL.deletingLastPathComponent().standardizedFileURL
            guard parentURL.path != currentURL.path else {
                break
            }
            currentURL = parentURL
        }

        return nil
    }

    private func repositoryRootForOpenCodeWorktree(from gitMetadata: String, worktreeRoot: String) -> String? {
        guard let firstLine = gitMetadata.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespacesAndNewlines),
               firstLine.hasPrefix("gitdir:") else {
            OpenCodeDebugLogger.log("opencode_worktree_git_parse_failed reason=missing_gitdir worktree=\(worktreeRoot)")
            return nil
        }

        let gitDirectory = firstLine.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        let expandedGitDirectory = NSString(string: gitDirectory).expandingTildeInPath
        let normalizedGitDirectory: String
        if expandedGitDirectory.hasPrefix("/") {
            normalizedGitDirectory = URL(fileURLWithPath: expandedGitDirectory).standardizedFileURL.path
        } else {
            normalizedGitDirectory = URL(fileURLWithPath: worktreeRoot, isDirectory: true)
                .appendingPathComponent(expandedGitDirectory)
                .standardizedFileURL.path
        }

        OpenCodeDebugLogger.log("opencode_worktree_gitdir_resolved worktree=\(worktreeRoot) gitdir=\(normalizedGitDirectory)")

        if let range = normalizedGitDirectory.range(of: "/.git/worktrees/") {
            return String(normalizedGitDirectory[..<range.lowerBound])
        }

        if normalizedGitDirectory.hasSuffix("/.git") {
            return URL(fileURLWithPath: normalizedGitDirectory).deletingLastPathComponent().standardizedFileURL.path
        }

        return nil
    }

    private func aliasPath(_ path: String, fromWorktreeRoot worktreeRoot: String, toRepositoryRoot repositoryRoot: String) -> String? {
        guard isPath(path, within: worktreeRoot) else {
            return nil
        }

        let relativePath = String(path.dropFirst(worktreeRoot.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !relativePath.isEmpty else {
            return repositoryRoot
        }

        return URL(fileURLWithPath: repositoryRoot, isDirectory: true)
            .appendingPathComponent(relativePath)
            .standardizedFileURL.path
    }

    private func isPath(_ path: String, within root: String) -> Bool {
        path == root || path.hasPrefix(root + "/")
    }

    private func configurationFileURL() -> URL {
        let appDirectory = Self.configurationDirectoryURL()
        try? FileManager.default.createDirectory(at: appDirectory, withIntermediateDirectories: true)
        return appDirectory.appendingPathComponent("settings.json")
    }

    private static func loadPersistedConfiguration() -> AppConfigurationFile? {
        let url = configurationDirectoryURL().appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url) else {
            return nil
        }

        return try? JSONDecoder().decode(AppConfigurationFile.self, from: data)
    }

    private static func configurationDirectoryURL() -> URL {
        let supportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)
        return supportDirectory.appendingPathComponent("AIFileBar", isDirectory: true)
    }

    private func ensureConfigurationFileExists(at url: URL) {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        persistConfigurationFile()
    }

    private func persistConfigurationFile() {
        let url = configurationFileURL()
        let file = AppConfigurationFile(systemSettings: systemSettings, fileListeningSettings: fileListeningSettings)
        guard let data = try? JSONEncoder().encode(file) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func applyConfigurationFile(from url: URL) {
        guard let data = try? Data(contentsOf: url) else {
            configurationStatusText = "导入失败：无法读取文件内容"
            return
        }

        guard let file = try? JSONDecoder().decode(AppConfigurationFile.self, from: data) else {
            configurationStatusText = "导入失败：JSON 格式不符合 AIFileBar 配置结构"
            return
        }

        systemSettings = file.systemSettings
        fileListeningSettings = file.fileListeningSettings
        persistSystemSettings()
        persistFileListeningSettings()
        configurationStatusText = "已导入配置文件：\(url.lastPathComponent)"
    }

    private func bundleIdentifier(for editor: PreferredEditor) -> String {
        switch editor {
        case .systemDefault:
            return ""
        case .visualStudioCode:
            return "com.microsoft.VSCode"
        case .cursor:
            return "com.todesktop.230313mzl4w4u92"
        case .zed:
            return "dev.zed.Zed"
        case .xcode:
            return "com.apple.dt.Xcode"
        case .windsurf:
            return "com.exafunction.windsurf"
        }
    }

    func tr(_ chinese: String, _ english: String) -> String {
        isEnglish ? english : chinese
    }
}
