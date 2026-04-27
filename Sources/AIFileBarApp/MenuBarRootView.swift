import SwiftUI

private enum MainSidebarTab: String, CaseIterable, Identifiable {
    case files
    case timeline
    case data
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .files:
            return "files"
        case .timeline:
            return "timeline"
        case .data:
            return "data"
        case .system:
            return "system"
        }
    }

    var systemImage: String {
        switch self {
        case .files:
            return "doc.on.doc"
        case .timeline:
            return "timeline.selection"
        case .data:
            return "chart.xyaxis.line"
        case .system:
            return "gearshape"
        }
    }
}

struct MenuBarRootView: View {
    @EnvironmentObject private var store: FileWatchStore
    @State private var selectedSidebarTab: MainSidebarTab = .files
    @State private var isNavigationCollapsed = false
    @State private var isFileTreeCollapsed = false
    @State private var endpointOverride = ""
    @State private var listeningPortsText = ""
    @State private var monitoredRootsText = ""
    @State private var ignoredRootsText = ""

    private let debugStateEnabled = true

    var body: some View {
        VStack(spacing: 12) {
            topBar
            content
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [AppThemeColors.windowGradientTop, AppThemeColors.windowGradientBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .onAppear {
            syncDraftValuesFromStore()
            AppDebugLogger.info("menu_bar_root_appear tab=\(selectedSidebarTab.rawValue)")
        }
        .onChange(of: selectedSidebarTab) { tab in
            AppDebugLogger.info("sidebar_tab_changed tab=\(tab.rawValue)")
            if tab == .files { return }
        }
        .onReceive(NotificationCenter.default.publisher(for: .aiFileBarOpenSystemSettings)) { _ in
            selectedSidebarTab = .system
        }
        .onReceive(NotificationCenter.default.publisher(for: .aiFileBarOpenFiles)) { _ in
            selectedSidebarTab = .files
        }
        .preferredColorScheme(preferredColorScheme)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Label("AI File Bar", systemImage: "bolt.badge.clock")
                .font(.system(size: 16, weight: .bold, design: .rounded))

            Spacer()

            Button(action: store.refresh) {
                Label(t("刷新", "Refresh"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 2)
    }

    private var statusStrip: some View {
        VStack(spacing: 8) {
            HStack {
                Text(store.sourceSummaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(store.listeningCountText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Label(store.integration.isEnabled ? "OpenCode 已启用" : "OpenCode 已禁用", systemImage: store.integration.isEnabled ? "bolt.horizontal.circle" : "bolt.horizontal.circle.fill")
                    .font(.caption)
                    .foregroundStyle(store.integration.isEnabled ? Color.blue : Color.secondary)

                Label(store.codexStatusText, systemImage: "terminal")
                    .font(.caption)
                    .foregroundStyle(Color.orange)

                Spacer()

                Text(store.endpointText)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var content: some View {
        HStack(spacing: 12) {
            navigationRail
                .frame(minWidth: isNavigationCollapsed ? 74 : 178, idealWidth: isNavigationCollapsed ? 74 : 178, maxWidth: isNavigationCollapsed ? 74 : 178, maxHeight: .infinity, alignment: .topLeading)

            activeContent
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var navigationRail: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                if !isNavigationCollapsed {
                    Text(t("导航", "Navigation"))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isNavigationCollapsed.toggle()
                    }
                } label: {
                    Image(systemName: isNavigationCollapsed ? "sidebar.right" : "sidebar.left")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            VStack(spacing: 8) {
                ForEach(MainSidebarTab.allCases) { tab in
                    Button {
                        selectedSidebarTab = tab
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: tab.systemImage)
                                .frame(width: 16)

                            if !isNavigationCollapsed {
                                Text(tabTitle(tab))
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                Spacer()
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(selectedSidebarTab == tab ? AppThemeColors.subduedFill : AppThemeColors.softFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(selectedSidebarTab == tab ? AppThemeColors.panelStroke : Color.clear, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()
        }
        .padding(14)
        .background(AppThemeColors.sidebar)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var activeContent: some View {
        Group {
            switch selectedSidebarTab {
            case .files:
                filesPage
            case .timeline:
                timelinePage
            case .data:
                dataPage
            case .system:
                systemConfigPanel
            }
        }
    }

    private var filesPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            filesPageHeader

            HStack(spacing: 12) {
                if !isFileTreeCollapsed {
                    GeometryReader { geometry in
                        let sidebarWidth = max(240, geometry.size.width / 3)

                        HStack(spacing: 12) {
                            fileTreeSidebar
                                .frame(width: sidebarWidth, alignment: .topLeading)
                                .layoutPriority(1)

                            fileWorkspace
                                .frame(maxWidth: max(420, geometry.size.width - sidebarWidth - 12), maxHeight: .infinity, alignment: .top)
                                .layoutPriority(0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    }
                    .transition(.move(edge: .leading).combined(with: .opacity))
                } else {
                    fileWorkspace
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private var timelinePage: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                timelinePageHeader
                timelineWorkspace
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 2)
        }
        .scrollIndicators(.visible)
    }

    private var dataPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            dataPageHeader
            ArchiveDashboardView()
                .environmentObject(store)
        }
        .onAppear {
            AppDebugLogger.info("data_page_appear archivedCount=\(store.archivedFiles.count) filteredCount=\(store.filteredArchivedFiles.count)")
        }
    }

    private var filesPageHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                compactSearchField

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isFileTreeCollapsed.toggle()
                    }
                } label: {
                    Label(isFileTreeCollapsed ? t("显示文件树", "Show Tree") : t("隐藏文件树", "Hide Tree"), systemImage: isFileTreeCollapsed ? "sidebar.leading" : "sidebar.squares.leading")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            filterAndDebugHeader(showSelectionStatus: true)
        }
    }

    private var timelinePageHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    panelTitle(t("时间线", "Timeline"))
                    Text(t("按 AI 引用/修改发生顺序浏览文件，替代目录式定位。", "Browse files by AI activity order instead of folder hierarchy."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                modifiedBadge
            }

            compactSearchField

            filterAndDebugHeader(showSelectionStatus: true)
        }
    }

    private var dataPageHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    panelTitle(t("数据", "Data"))
                    Text(t("不按目录看文件，而是把所有停止监听的数据沉淀为可分析的时间序列与分布视图。", "Move away from folders and turn stopped files into an analyzable time-series dashboard."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    debugPill(label: "archive", value: store.archivedFilesCountText)
                    debugPill(label: "query", value: store.dashboardSearchQuery.isEmpty ? "<empty>" : store.dashboardSearchQuery)
                }
            }

            compactSearchField
        }
    }

    private var filterAndDebugHeader: some View {
        filterAndDebugHeader(showSelectionStatus: true)
    }

    private func filterAndDebugHeader(showSelectionStatus: Bool) -> some View {
        VStack(spacing: 8) {
            DateTimeFilterBar()
                .environmentObject(store)

            if debugStateEnabled {
                debugStateStrip
            }

            HStack(spacing: 10) {
                if showSelectionStatus {
                    selectionStatusPill
                }

                Spacer()

                actionToolbar
            }
        }
    }

    private var debugStateStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                debugPill(label: "tab", value: selectedSidebarTab.rawValue)
                debugPill(label: "all", value: "\(store.files.count)")
                debugPill(label: "visible", value: "\(store.filteredFilesCount)")
                debugPill(label: "modified", value: store.modifiedFilesCountText)
            }

            HStack(spacing: 8) {
                debugPill(label: "search", value: store.searchText.isEmpty ? "<empty>" : store.searchText)
                debugPill(label: "time", value: store.timeFilter.isEnabled ? store.timeFilterSummaryText : "off")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var systemConfigPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                panelTitle(t("系统配置", "System Settings"))

                configGroup(t("界面外观", "Appearance")) {
                    Picker(t("主题", "Theme"), selection: Binding(
                        get: { store.systemSettings.theme },
                        set: { store.updateTheme($0) }
                    )) {
                        Text(t("跟随系统", "Follow System")).tag(AppTheme.system)
                        Text(t("浅色", "Light")).tag(AppTheme.light)
                        Text(t("暗色", "Dark")).tag(AppTheme.dark)
                    }
                    .pickerStyle(.menu)

                    Picker(t("语言", "Language"), selection: Binding(
                        get: { store.systemSettings.language },
                        set: { store.updateLanguage($0) }
                    )) {
                        Text("中文").tag(AppLanguage.chinese)
                        Text("English").tag(AppLanguage.english)
                    }
                    .pickerStyle(.menu)
                }

                configGroup(t("OpenCode 集成", "OpenCode Integration")) {
                    Toggle(t("启用 OpenCode 自动接入", "Enable OpenCode Auto Connect"), isOn: Binding(
                        get: { store.integration.isEnabled },
                        set: { store.setIntegrationEnabled($0) }
                    ))

                    TextField(t("可选：手动指定 OpenCode 地址", "Optional: set OpenCode endpoint manually"), text: $endpointOverride)
                        .onSubmit {
                            store.reconnect(using: endpointOverride)
                        }

                    Button(t("重新连接", "Reconnect")) {
                        store.reconnect(using: endpointOverride)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                configGroup(t("默认编辑器", "Preferred Editor")) {
                    Picker(t("打开文件时优先使用", "Open files with"), selection: Binding(
                        get: { store.systemSettings.preferredEditor },
                        set: { store.updatePreferredEditor($0) }
                    )) {
                        ForEach(PreferredEditor.allCases) { editor in
                            Text(editor.localizedTitle(isEnglish: store.isEnglish)).tag(editor)
                        }
                    }
                    .pickerStyle(.menu)

                    Text("\(t("当前", "Current"))：\(store.preferredEditorSummaryText)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                configGroup(t("监听端口", "Listening Ports")) {
                    TextField(t("例如 55133, 55222, 50605", "For example 55133, 55222, 50605"), text: $listeningPortsText)
                        .onSubmit {
                            store.updateListeningPorts(listeningPortsText)
                        }

                    Button(t("保存端口配置", "Save Ports")) {
                        store.updateListeningPorts(listeningPortsText)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Text("\(t("当前端口", "Current Ports"))：\(store.listeningPortsSummaryText)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                configGroup(t("版本与更新", "Version & Updates")) {
                    Text("\(t("当前版本", "Current Version"))：\(store.appVersionText)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text("\(t("更新状态", "Update Status"))：\(store.updateCheckStatusText)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if !store.latestReleaseName.isEmpty {
                        Text("\(t("最新 Release", "Latest Release"))：\(store.latestReleaseName)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Toggle(t("启动时自动检查更新", "Check for updates on launch"), isOn: Binding(
                        get: { store.systemSettings.automaticallyChecksForUpdates },
                        set: { store.updateAutomaticallyChecksForUpdates($0) }
                    ))

                    HStack(spacing: 8) {
                        Button(store.isCheckingForUpdates ? t("检查中...", "Checking...") : t("立即检查更新", "Check Now")) {
                            Task {
                                await store.checkForUpdates()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(store.isCheckingForUpdates)

                        Button(t("打开 Releases 页面", "Open Releases")) {
                            store.openReleasesPage()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                configGroup(t("文件监听策略", "File Filtering")) {
                    Text(t("这里只做 AI 事件文件路径过滤，不扫描业务目录。", "This only filters file paths from AI events and does not scan project folders."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text(t("默认推荐桌面、文稿与下载目录，你也可以改成自己的常用位置。", "Desktop, Documents, and Downloads are recommended by default, and you can change them to your own preferred folders."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    labeledEditor(title: t("默认监听目录", "Allowed Roots"), text: $monitoredRootsText)
                    labeledEditor(title: t("忽略目录", "Ignored Roots"), text: $ignoredRootsText)

                    Toggle(t("忽略 0 文件大小项", "Ignore Zero-Byte Files"), isOn: Binding(
                        get: { store.fileListeningSettings.ignoreEmptyDirectories },
                        set: { store.updateIgnoreEmptyDirectories($0) }
                    ))

                    Button(t("保存监听策略", "Save Filter Rules")) {
                        store.updateMonitoredRoots(monitoredRootsText)
                        store.updateIgnoredRoots(ignoredRootsText)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                configGroup(t("配置文件", "Configuration File")) {
                    Text(store.configurationFilePath)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppThemeColors.codeBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    HStack(spacing: 8) {
                        Button(t("打开", "Open")) {
                            store.openConfigurationFile()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button(t("导入", "Import")) {
                            store.importConfigurationFile()
                            syncDraftValuesFromStore()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(t("导出", "Export")) {
                            store.exportConfigurationFile()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if !store.configurationStatusText.isEmpty {
                        Text(store.configurationStatusText)
                            .font(.footnote)
                            .foregroundStyle(store.configurationStatusText.hasPrefix("导入失败") || store.configurationStatusText.hasPrefix("导出失败") ? Color.red : Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(14)
        .background(AppThemeColors.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .scrollIndicators(.hidden)
    }

    private var fileWorkspace: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(store.sourceSummaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(store.endpointText)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            fileList
        }
        .padding(14)
        .background(AppThemeColors.panel)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var timelineWorkspace: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(store.sourceSummaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(t("按最新活动排序", "Sorted by latest activity"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(store.endpointText)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            FileTimelineView(sections: store.timelineSections)
                .environmentObject(store)
        }
        .padding(14)
        .background(AppThemeColors.panel)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var fileTreeSidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                panelTitle(t("文件树", "File Tree"))
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isFileTreeCollapsed = true
                    }
                } label: {
                    Image(systemName: "sidebar.trailing")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text(t("点击树节点可定位右侧卡片", "Click a tree node to locate the card on the right"))
                .font(.caption2)
                .foregroundStyle(.secondary)

            FileSidebarTreeView(nodes: store.filteredTree)
                .environmentObject(store)
        }
        .padding(14)
        .background(AppThemeColors.panel)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var fileList: some View {
        Group {
            if store.filteredFiles.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.secondary)

                    Text("没有匹配的文件")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))

                    Text(t("调整搜索词，或者继续在 OpenCode / Codex 中引用和编辑文件。", "Adjust the query or continue referencing and editing files in OpenCode / Codex."))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(20)
                .background(AppThemeColors.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(store.filteredFiles) { file in
                                FileRowView(file: file)
                                    .environmentObject(store)
                                    .id(file.id)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onAppear {
                        store.markFilteredFilesAsRead()
                    }
                    .onChange(of: store.filteredFiles.map(\.id).joined(separator: "|")) { _ in
                        store.markFilteredFilesAsRead()
                    }
                    .onChange(of: store.focusedFileID) { focusedFileID in
                        guard let focusedFileID else { return }
                        withAnimation(.easeInOut(duration: 0.18)) {
                            proxy.scrollTo(focusedFileID, anchor: .top)
                        }
                    }
                }
            }
        }
    }

    private func panelTitle(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 18, weight: .bold, design: .rounded))
    }

    private func panelSubtitle(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
    }

    private var modifiedBadge: some View {
        HStack(spacing: 8) {
            Text(t("已修改", "Modified"))
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(AppThemeColors.tintText)
            Text(store.modifiedFilesCountText)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(minWidth: 24)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(AppThemeColors.badgeFill)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppThemeColors.accentFill)
        .clipShape(Capsule())
    }

    private var compactSearchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(t("搜索文件名、目录、来源", "Search files, folders, sources"), text: $store.searchText)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppThemeColors.elevated)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var selectionStatusPill: some View {
        Text(store.selectionCountText)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AppThemeColors.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func debugPill(label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppThemeColors.softFill)
        .clipShape(Capsule())
    }

    private var actionToolbar: some View {
        HStack(spacing: 8) {
            Button(t("全部已读", "Mark All Read")) {
                store.markAllAsRead()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.unreadFilesCount == 0)

            Button(t("清除选择", "Clear Selection")) {
                store.clearSelection()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.selectedFileIDs.isEmpty)

            Button(role: .destructive) {
                store.stopListeningToSelectedFiles()
            } label: {
                Label(t("停止监听已选", "Stop Selected"), systemImage: "bell.slash")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.selectedFileIDs.isEmpty)

            Button(role: .destructive) {
                store.clearAllListeningFiles()
            } label: {
                Label(t("清空监听", "Clear All"), systemImage: "trash.slash")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.files.isEmpty)
        }
    }

    private func configGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        GroupBox(title) {
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(.top, 6)
        }
    }

    private func labeledEditor(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: text)
                .font(.system(size: 12, weight: .regular, design: .monospaced))
                .frame(height: 84)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppThemeColors.panelStroke, lineWidth: 1))
        }
    }

    private func syncDraftValuesFromStore() {
        endpointOverride = store.integration.endpointOverride
        listeningPortsText = store.systemSettings.listeningPortsText
        monitoredRootsText = store.fileListeningSettings.monitoredRootsText
        ignoredRootsText = store.fileListeningSettings.ignoredRootsText
    }

    private var preferredColorScheme: ColorScheme? {
        switch store.systemSettings.theme {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    private func tabTitle(_ tab: MainSidebarTab) -> String {
        switch tab {
        case .files:
            return t("文件", "Files")
        case .timeline:
            return t("时间线", "Timeline")
        case .data:
            return t("数据", "Data")
        case .system:
            return t("系统配置", "System")
        }
    }

    private func t(_ chinese: String, _ english: String) -> String {
        store.tr(chinese, english)
    }
}
