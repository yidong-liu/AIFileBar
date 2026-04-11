import SwiftUI

struct FileRowView: View {
    @EnvironmentObject private var store: FileWatchStore
    let file: FileRecord

    private var isSelected: Bool {
        store.selectedFileIDs.contains(file.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    store.toggleSelection(for: file)
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        .frame(width: 24)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: iconName)
                            .font(.body)
                            .foregroundStyle(iconColor)

                        Text(file.fileName)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .lineLimit(2)

                        Spacer(minLength: 0)
                    }

                    Text(file.path)
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        badge(file.sourceName)
                        if file.isModified {
                            badge("已修改")
                        }
                        badge(file.folderName)
                        Text(file.modifiedText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("引用于 \(file.referencedText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(file.sizeText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 8) {
                actionButton("预览", systemImage: "eye") { store.quickLook(file) }
                actionButton("打开", systemImage: "arrow.up.forward.app") { store.open(file) }
                actionButton("定位", systemImage: "folder") { store.reveal(file) }
                actionButton("复制路径", systemImage: "doc.on.doc") { store.copyPath(file) }
                actionButton("停止监听", systemImage: "bell.slash") { store.stopListening(to: file) }
            }
        }
        .padding(12)
        .background(isSelected ? AppThemeColors.softFill : AppThemeColors.elevated)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isSelected ? Color.accentColor.opacity(0.45) : AppThemeColors.panelStroke, lineWidth: 1)
        )
    }

    private var iconName: String {
        if file.isImage { return "photo" }
        if file.isText { return "doc.text" }
        return "doc"
    }

    private var iconColor: Color {
        if file.isImage { return .orange }
        if file.isText { return .blue }
        return .gray
    }

    private func badge(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppThemeColors.softFill)
            .clipShape(Capsule())
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}
