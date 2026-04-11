import SwiftUI

private enum SettingsSidebarItem: String, CaseIterable, Identifiable {
    case fileListening
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fileListening:
            return "文件监听"
        case .system:
            return "系统配置"
        }
    }

    var systemImage: String {
        switch self {
        case .fileListening:
            return "dot.radiowaves.left.and.right"
        case .system:
            return "gearshape"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: FileWatchStore
    @State private var endpointOverride = ""
    @State private var listeningPortsText = ""
    @State private var monitoredRootsText = ""
    @State private var ignoredRootsText = ""
    @State private var selectedItem: SettingsSidebarItem = .fileListening

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detailPanel
        }
        .onAppear {
            endpointOverride = store.integration.endpointOverride
            listeningPortsText = store.systemSettings.listeningPortsText
            monitoredRootsText = store.fileListeningSettings.monitoredRootsText
            ignoredRootsText = store.fileListeningSettings.ignoredRootsText
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AI File Bar 设置")
                .font(.system(size: 22, weight: .bold, design: .rounded))

            ForEach(SettingsSidebarItem.allCases) { item in
                Button {
                    selectedItem = item
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.systemImage)
                            .frame(width: 16)
                        Text(item.title)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(selectedItem == item ? Color.accentColor.opacity(0.16) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
        .padding(18)
        .frame(minWidth: 180, idealWidth: 180, maxWidth: 180, maxHeight: .infinity, alignment: .topLeading)
        .background(AppThemeColors.softFill)
    }

    private var detailPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch selectedItem {
                case .fileListening:
                    fileListeningPanel
                case .system:
                    systemPanel
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var fileListeningPanel: some View {
        Group {
            sectionTitle("文件监听")

            GroupBox("监听策略") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("这里只做 AI 事件文件路径过滤，不扫描业务目录。只有命中默认监听目录，且不在忽略目录中的文件，才会进入列表。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("默认监听目录")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextEditor(text: $monitoredRootsText)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .frame(height: 92)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppThemeColors.panelStroke, lineWidth: 1))
                        Text("每行一个目录。默认推荐桌面、文稿与下载；当前：\(store.monitoredRootsSummaryText)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("忽略目录")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextEditor(text: $ignoredRootsText)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .frame(height: 92)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppThemeColors.panelStroke, lineWidth: 1))
                        Text("每行一个目录。当前：\(store.ignoredRootsSummaryText)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Toggle("忽略 0 文件大小项", isOn: Binding(
                        get: { store.fileListeningSettings.ignoreEmptyDirectories },
                        set: { store.updateIgnoreEmptyDirectories($0) }
                    ))

                    HStack {
                        Button("保存监听策略") {
                            store.updateMonitoredRoots(monitoredRootsText)
                            store.updateIgnoredRoots(ignoredRootsText)
                        }
                        .buttonStyle(.borderedProminent)

                        Spacer()
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("配置文件") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("配置文件会保存监听策略、忽略项、默认编辑器和监听端口。你可以直接打开编辑，或者导入已有 JSON 配置。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("配置文件路径")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(store.configurationFilePath)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppThemeColors.codeBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(AppThemeColors.panelStroke, lineWidth: 1)
                            )
                    }

                    HStack {
                        Button("打开配置文件") {
                            store.openConfigurationFile()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("导入配置文件") {
                            store.importConfigurationFile()
                            monitoredRootsText = store.fileListeningSettings.monitoredRootsText
                            ignoredRootsText = store.fileListeningSettings.ignoredRootsText
                            listeningPortsText = store.systemSettings.listeningPortsText
                        }
                        .buttonStyle(.bordered)

                        Button("导出配置文件") {
                            store.exportConfigurationFile()
                        }
                        .buttonStyle(.bordered)

                        Spacer()
                    }

                    if !store.configurationStatusText.isEmpty {
                        Text(store.configurationStatusText)
                            .font(.footnote)
                            .foregroundStyle(store.configurationStatusText.hasPrefix("导入失败") || store.configurationStatusText.hasPrefix("导出失败") ? Color.red : Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("OpenCode 集成") {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("启用 OpenCode 自动接入", isOn: Binding(
                        get: { store.integration.isEnabled },
                        set: { store.setIntegrationEnabled($0) }
                    ))

                    TextField("可选：手动指定 OpenCode 地址，例如 http://127.0.0.1:50605", text: $endpointOverride)
                        .onSubmit {
                            store.reconnect(using: endpointOverride)
                        }

                    HStack {
                        Button("重新连接") {
                            store.reconnect(using: endpointOverride)
                        }
                        .buttonStyle(.borderedProminent)

                        Spacer()

                        Stepper("最多保留 \(store.integration.maxRecentFiles) 个文件", value: Binding(
                            get: { store.integration.maxRecentFiles },
                            set: { store.updateMaxRecentFiles($0) }
                        ), in: 10...200, step: 10)
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private var systemPanel: some View {
        Group {
            sectionTitle("系统配置")

            GroupBox("默认编辑器") {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("打开文件时优先使用", selection: Binding(
                        get: { store.systemSettings.preferredEditor },
                        set: { store.updatePreferredEditor($0) }
                    )) {
                        ForEach(PreferredEditor.allCases) { editor in
                            Text(editor.localizedTitle(isEnglish: store.isEnglish)).tag(editor)
                        }
                    }
                    .pickerStyle(.menu)

                    Text("当前：\(store.preferredEditorSummaryText)。点击文件卡片上的“打开”时，会优先尝试用这里配置的编辑器。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 6)
            }

            GroupBox("监听端口") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("例如 55133, 55222, 50605", text: $listeningPortsText)
                        .onSubmit {
                            store.updateListeningPorts(listeningPortsText)
                        }

                    HStack {
                        Button("保存端口配置") {
                            store.updateListeningPorts(listeningPortsText)
                        }
                        .buttonStyle(.borderedProminent)

                        Spacer()

                        Text("当前端口：\(store.listeningPortsSummaryText)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("版本与更新") {
                VStack(alignment: .leading, spacing: 12) {
                    row(title: "当前版本", value: store.appVersionText)
                    row(title: "更新状态", value: store.updateCheckStatusText)

                    if !store.latestReleaseName.isEmpty {
                        row(title: "最新 Release", value: store.latestReleaseName)
                    }

                    Toggle("启动时自动检查更新", isOn: Binding(
                        get: { store.systemSettings.automaticallyChecksForUpdates },
                        set: { store.updateAutomaticallyChecksForUpdates($0) }
                    ))

                    HStack {
                        Button(store.isCheckingForUpdates ? "检查中..." : "立即检查更新") {
                            Task {
                                await store.checkForUpdates()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isCheckingForUpdates)

                        Button("打开 Releases 页面") {
                            store.openReleasesPage()
                        }
                        .buttonStyle(.bordered)

                        Spacer()
                    }
                }
                .padding(.top, 6)
            }

            GroupBox("当前状态") {
                VStack(alignment: .leading, spacing: 12) {
                    row(title: "连接状态", value: store.integration.connectionSummary)
                    row(title: "Codex 状态", value: store.codexStatusText)
                    row(title: "当前地址", value: store.endpointText)

                    if let lastEventAt = store.integration.lastEventAt {
                        row(title: "最近事件", value: lastEventAt.formatted(date: .abbreviated, time: .shortened))
                    }

                    if !store.integration.lastErrorMessage.isEmpty {
                        row(title: "最近错误", value: store.integration.lastErrorMessage)

                        Button("清除错误提示") {
                            store.clearError()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 24, weight: .bold, design: .rounded))
    }

    private func row(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
        }
    }
}
