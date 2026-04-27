import SwiftUI

struct FileTimelineView: View {
    @EnvironmentObject private var store: FileWatchStore

    let sections: [FileTimelineSection]

    @State private var selectedScope: TimelineScope = .all
    @State private var activeSectionID: Date?

    private var visibleSections: [FileTimelineSection] {
        sections.filter { selectedScope.matches(section: $0) }
    }

    private var visibleItems: [FileTimelineItem] {
        visibleSections.flatMap(\.items)
    }

    private var activeSection: FileTimelineSection? {
        if let activeSectionID,
           let match = visibleSections.first(where: { Calendar.current.isDate($0.id, inSameDayAs: activeSectionID) }) {
            return match
        }
        return visibleSections.first
    }

    private var visibleRangeText: String {
        guard let activeSection else {
            return store.tr("当前范围：暂无数据", "Current Range: No Data")
        }

        return store.tr(
            "当前范围：\(activeSection.title) · \(activeSection.subtitle)",
            "Current Range: \(activeSection.title) · \(activeSection.subtitle)"
        )
    }

    private var focusedTimelineItem: FileTimelineItem? {
        guard let focusedFileID = store.focusedFileID else {
            return visibleItems.first
        }
        return visibleItems.first(where: { $0.file.id == focusedFileID }) ?? visibleItems.first
    }

    var body: some View {
        Group {
            if visibleSections.isEmpty {
                emptyState
            } else {
                timelineLayout
            }
        }
        .onAppear {
            if activeSectionID == nil {
                activeSectionID = visibleSections.first?.id
            }
        }
        .onChange(of: selectedScope) { _ in
            activeSectionID = visibleSections.first?.id
        }
        .onChange(of: visibleSections.map(\.id)) { ids in
            guard let current = activeSectionID,
                  ids.contains(where: { Calendar.current.isDate($0, inSameDayAs: current) }) else {
                activeSectionID = ids.first
                return
            }
        }
    }

    private var timelineLayout: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 12) {
                timelineFilterAndRangeBar

                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(visibleSections) { section in
                        timelineLane(for: section, cardWidth: 420)
                            .id(section.id)
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 2)
            }
            .onChange(of: store.focusedFileID) { focusedFileID in
                guard let focusedFileID,
                      let targetSection = visibleSections.first(where: { section in
                          section.items.contains(where: { $0.file.id == focusedFileID })
                      }) else { return }
                activeSectionID = targetSection.id
                withAnimation(.easeInOut(duration: 0.18)) {
                    proxy.scrollTo(targetSection.id, anchor: .top)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .aiFileBarFocusTimelineSection)) { notification in
                guard let sectionID = notification.object as? Date else { return }
                activeSectionID = sectionID
                withAnimation(.easeInOut(duration: 0.18)) {
                    proxy.scrollTo(sectionID, anchor: .top)
                }
            }
        }
    }

    private var timelineFilterAndRangeBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(store.tr("时间筛选", "Timeline Filter"))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)

                ForEach(TimelineScope.allCases) { scope in
                    scopeButton(scope)
                }

                Spacer(minLength: 0)

                Text(visibleRangeText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            timelineRangeStrip
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AppThemeColors.elevated)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func scopeButton(_ scope: TimelineScope) -> some View {
        let isSelected = selectedScope == scope

        return Button {
            selectedScope = scope
        } label: {
            Text(scope.title(store: store))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? AppThemeColors.accentFill : AppThemeColors.softFill)
                .foregroundStyle(isSelected ? AppThemeColors.tintText : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var timelineRangeStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(visibleSections) { section in
                    rangeSegment(for: section)
                }
            }
            .padding(.vertical, 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rangeSegment(for section: FileTimelineSection) -> some View {
        let isActive = isActiveSection(section)
        let width = max(120, CGFloat(section.items.count) * 22)

        return Button {
            activeSectionID = section.id
            NotificationCenter.default.post(name: .aiFileBarFocusTimelineSection, object: section.id)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isActive ? Color.accentColor : AppThemeColors.timelineNode)
                        .frame(width: 8, height: 8)

                    Rectangle()
                        .fill(isActive ? Color.accentColor.opacity(0.9) : AppThemeColors.timelineLine)
                        .frame(height: 3)
                }

                HStack {
                    Text(section.title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text("\(section.items.count)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Text(section.subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(10)
            .frame(width: width, alignment: .leading)
            .background(isActive ? AppThemeColors.accentFill.opacity(0.65) : AppThemeColors.softFill)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isActive ? Color.accentColor.opacity(0.45) : AppThemeColors.panelStroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func timelineLane(for section: FileTimelineSection, cardWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            laneHeader(for: section)
            laneMiniTimeline(for: section)

            ScrollView(.horizontal, showsIndicators: true) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(section.items) { item in
                        timelineItemCard(item)
                            .frame(width: cardWidth, alignment: .leading)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.visible)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppThemeColors.elevated)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isActiveSection(section) ? Color.accentColor.opacity(0.4) : AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            activeSectionID = section.id
        }
    }

    private func laneHeader(for section: FileTimelineSection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(section.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))

                timelineBadge(store.tr("共 \(section.items.count) 个文件", "\(section.items.count) files"), tint: AppThemeColors.softFill)

                Spacer(minLength: 0)
            }

            Text(section.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func laneMiniTimeline(for section: FileTimelineSection) -> some View {
        let dots = Array(section.items.prefix(24))

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Array(dots.enumerated()), id: \.element.id) { index, item in
                    VStack(spacing: 4) {
                        Circle()
                            .fill(item.file.isModified ? AppThemeColors.timelineModifiedFill : AppThemeColors.timelineNode)
                            .frame(width: 9, height: 9)

                        if index < dots.count - 1 {
                            Rectangle()
                                .fill(AppThemeColors.timelineLine)
                                .frame(maxWidth: .infinity)
                                .frame(height: 2)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text(section.items.first?.activityAt.formatted(date: .omitted, time: .shortened) ?? "--")
                Spacer()
                if section.items.count > dots.count {
                    Text(store.tr("+\(section.items.count - dots.count) 个", "+\(section.items.count - dots.count) more"))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                Text(section.items.last?.activityAt.formatted(date: .omitted, time: .shortened) ?? "--")
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(AppThemeColors.softFill)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func timelineItemCard(_ item: FileTimelineItem) -> some View {
        let file = item.file
        let isSelected = store.selectedFileIDs.contains(file.id)
        let isFocused = store.focusedFileID == file.id

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                Circle()
                    .fill(isFocused ? Color.accentColor : AppThemeColors.timelineNode)
                    .frame(width: 12, height: 12)
                    .overlay(
                        Circle()
                            .stroke(isFocused ? Color.accentColor.opacity(0.28) : AppThemeColors.timelineNode.opacity(0.28), lineWidth: 6)
                    )

                Text(file.timelineActivityText)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                if file.isModified {
                    timelineBadge(store.tr("已修改", "Modified"), tint: AppThemeColors.timelineModifiedFill)
                }

                timelineBadge(file.sourceName, tint: AppThemeColors.softFill)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(file.fileName)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .lineLimit(2)

                    Text(file.path)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 8) {
                    detailChip(title: store.tr("目录", "Folder"), value: file.folderName)
                    detailChip(title: store.tr("大小", "Size"), value: file.sizeText)
                    detailChip(title: store.tr("引用", "Referenced"), value: file.referencedText)
                    detailChip(title: store.tr("活动", "Activity"), value: item.activityAt.formatted(date: .abbreviated, time: .shortened))
                }
                .frame(minWidth: 140, idealWidth: 170, maxWidth: 220, alignment: .leading)
            }

            HStack(spacing: 8) {
                actionButton(store.tr("聚焦", "Focus"), systemImage: "scope") {
                    store.focus(file)
                }
                actionButton(store.tr("预览", "Preview"), systemImage: "eye") {
                    store.quickLook(file)
                }
                actionButton(store.tr("打开", "Open"), systemImage: "arrow.up.forward.app") {
                    store.open(file)
                }
            }

            HStack(spacing: 8) {
                actionButton(store.selectedFileIDs.contains(file.id) ? store.tr("取消选中", "Deselect") : store.tr("选中", "Select"), systemImage: store.selectedFileIDs.contains(file.id) ? "checkmark.circle.fill" : "circle") {
                    store.toggleSelection(for: file)
                }
                actionButton(store.tr("Finder 定位", "Reveal"), systemImage: "folder") {
                    store.reveal(file)
                }
                actionButton(store.tr("复制路径", "Copy Path"), systemImage: "doc.on.doc") {
                    store.copyPath(file)
                }
                actionButton(store.tr("停止监听", "Stop Listening"), systemImage: "bell.slash") {
                    store.stopListening(to: file)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected || isFocused ? AppThemeColors.softFill : AppThemeColors.panel)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFocused ? Color.accentColor.opacity(0.45) : AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {
            activeSectionID = sectionID(for: item)
            store.focus(file)
        }
    }

    private func detailChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppThemeColors.softFill)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "timeline.selection")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)

            Text(store.tr("当前筛选下还没有时间线记录", "No timeline records under the current filter"))
                .font(.system(size: 16, weight: .semibold, design: .rounded))

            Text(store.tr("可以切换到全部 / 今天 / 昨天，或继续在 OpenCode / Codex 中引用和修改文件。", "Switch between All / Today / Yesterday, or keep referencing and modifying files in OpenCode / Codex."))
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
        .background(AppThemeColors.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func timelineBadge(_ value: String, tint: Color) -> some View {
        Text(value)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint)
            .clipShape(Capsule())
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func sectionID(for item: FileTimelineItem) -> Date? {
        visibleSections.first(where: { section in
            section.items.contains(where: { $0.id == item.id })
        })?.id
    }

    private func isActiveSection(_ section: FileTimelineSection) -> Bool {
        guard let activeSectionID else {
            return visibleSections.first?.id == section.id
        }
        return Calendar.current.isDate(section.id, inSameDayAs: activeSectionID)
    }
}

private enum TimelineScope: String, CaseIterable, Identifiable {
    case all
    case today
    case yesterday
    case earlier

    var id: String { rawValue }

    @MainActor
    func title(store: FileWatchStore) -> String {
        switch self {
        case .all:
            return store.tr("全部", "All")
        case .today:
            return store.tr("今天", "Today")
        case .yesterday:
            return store.tr("昨天", "Yesterday")
        case .earlier:
            return store.tr("更早", "Earlier")
        }
    }

    func matches(section: FileTimelineSection) -> Bool {
        switch self {
        case .all:
            return true
        case .today:
            return section.title == "今天" || section.title == "Today"
        case .yesterday:
            return section.title == "昨天" || section.title == "Yesterday"
        case .earlier:
            return section.title == "更早" || section.title == "Earlier"
        }
    }
}

extension Notification.Name {
    static let aiFileBarFocusTimelineSection = Notification.Name("aiFileBarFocusTimelineSection")
}
