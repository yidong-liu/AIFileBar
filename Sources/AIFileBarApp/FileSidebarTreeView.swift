import SwiftUI

struct FileSidebarTreeView: View {
    @EnvironmentObject private var store: FileWatchStore

    let nodes: [FileTreeNode]

    @State private var expandedFolderIDs: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("文件")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(store.filteredFiles.count)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            if nodes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("还没有文件")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Text("等待 OpenCode 事件把引用过的文件送进来。")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(AppThemeColors.elevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ScrollView([.horizontal, .vertical]) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(nodes) { node in
                            FileSidebarNodeRow(
                                node: node,
                                depth: 0,
                                expandedFolderIDs: $expandedFolderIDs
                            )
                        }
                    }
                    .frame(minWidth: 320, maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(12)
        .background(AppThemeColors.softFill)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear {
            expandedFolderIDs.formUnion(folderIDs(in: nodes))
        }
        .onChange(of: treeSignature) { _ in
            expandedFolderIDs.formUnion(folderIDs(in: nodes))
        }
    }

    private var treeSignature: String {
        flattenIDs(in: nodes).joined(separator: "|")
    }

    private func flattenIDs(in nodes: [FileTreeNode]) -> [String] {
        nodes.flatMap { node in
            [node.id] + flattenIDs(in: node.children)
        }
    }

    private func folderIDs(in nodes: [FileTreeNode]) -> Set<String> {
        Set(nodes.flatMap { node in
            (node.isFolder ? [node.id] : []) + Array(folderIDs(in: node.children))
        })
    }
}

private struct FileSidebarNodeRow: View {
    @EnvironmentObject private var store: FileWatchStore

    let node: FileTreeNode
    let depth: Int
    @Binding var expandedFolderIDs: Set<String>

    private var isExpanded: Bool {
        expandedFolderIDs.contains(node.id)
    }

    private var isSelected: Bool {
        guard let file = node.file else { return false }
        return store.selectedFileIDs.contains(file.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: handleTap) {
                HStack(spacing: 6) {
                    Color.clear
                        .frame(width: CGFloat(depth) * 14, height: 1)

                    if node.isFolder {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 10)
                    } else {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 4, weight: .bold))
                            .foregroundStyle(.clear)
                            .frame(width: 10)
                    }

                    Image(systemName: node.isFolder ? (isExpanded ? "folder.fill" : "folder") : iconName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(node.isFolder ? AppThemeColors.folderTint : fileColor)

                    Text(node.name)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium, design: .default))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(Color.primary)

                    if node.containsUnread {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 7, height: 7)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(rowBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            if node.isFolder && isExpanded {
                ForEach(node.children) { child in
                    FileSidebarNodeRow(
                        node: child,
                        depth: depth + 1,
                        expandedFolderIDs: $expandedFolderIDs
                    )
                }
            }
        }
    }

    private var rowBackground: some ShapeStyle {
        if isSelected {
            return AnyShapeStyle(Color.accentColor.opacity(0.18))
        }

        return AnyShapeStyle(Color.clear)
    }

    private var iconName: String {
        guard let file = node.file else { return "doc" }
        if file.isImage { return "photo" }
        if file.isText { return "doc.text" }
        return "doc"
    }

    private var fileColor: Color {
        guard let file = node.file else { return .secondary }
        if file.isImage { return .orange }
        if file.isText { return .blue }
        return .secondary
    }

    private func handleTap() {
        if node.isFolder {
            if isExpanded {
                expandedFolderIDs.remove(node.id)
            } else {
                expandedFolderIDs.insert(node.id)
            }
            return
        }

        guard let file = node.file else { return }
        store.focus(file)
    }
}
