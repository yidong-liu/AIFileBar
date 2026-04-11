import Foundation

struct FileTreeNode: Identifiable, Hashable {
    let id: String
    let name: String
    let relativePath: String
    let file: FileRecord?
    let children: [FileTreeNode]
    let containsUnread: Bool

    var isFolder: Bool {
        file == nil
    }

    var hasUnreadSelf: Bool {
        file?.isRead == false
    }

    static func build(from files: [FileRecord]) -> [FileTreeNode] {
        let sortedFiles = files.sorted { lhs, rhs in
            lhs.path.localizedStandardCompare(rhs.path) == .orderedAscending
        }

        let commonPrefix = sharedBasePath(for: sortedFiles.map(\.path))
        let root = MutableNode(name: "", relativePath: "")

        for file in sortedFiles {
            let relativePath = makeRelativePath(for: file.path, basePath: commonPrefix)
            let components = relativePath
                .split(separator: "/")
                .map(String.init)

            guard !components.isEmpty else { continue }

            var cursor = root
            var builtPath: [String] = []

            for component in components.dropLast() {
                builtPath.append(component)
                cursor = cursor.folder(named: component, relativePath: builtPath.joined(separator: "/"))
            }

            builtPath.append(file.fileName)
            cursor.children.append(
                MutableNode(
                    name: file.fileName,
                    relativePath: builtPath.joined(separator: "/"),
                    file: file
                )
            )
        }

        return root.snapshotChildren()
    }

    private static func sharedBasePath(for paths: [String]) -> String {
        guard var prefixComponents = paths.first?.split(separator: "/").map(String.init), !prefixComponents.isEmpty else {
            return ""
        }

        for path in paths.dropFirst() {
            let components = path.split(separator: "/").map(String.init)
            var index = 0
            while index < prefixComponents.count && index < components.count && prefixComponents[index] == components[index] {
                index += 1
            }
            prefixComponents = Array(prefixComponents.prefix(index))
            if prefixComponents.isEmpty {
                break
            }
        }

        return prefixComponents.joined(separator: "/")
    }

    private static func makeRelativePath(for absolutePath: String, basePath: String) -> String {
        guard !basePath.isEmpty else {
            return absolutePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }

        let normalizedBase = "/" + basePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if absolutePath == normalizedBase {
            return NSString(string: absolutePath).lastPathComponent
        }

        if absolutePath.hasPrefix(normalizedBase + "/") {
            return String(absolutePath.dropFirst(normalizedBase.count + 1))
        }

        return absolutePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

private final class MutableNode {
    let name: String
    let relativePath: String
    let file: FileRecord?
    var children: [MutableNode]

    var containsUnread: Bool {
        if file?.isRead == false {
            return true
        }
        return children.contains { $0.containsUnread }
    }

    init(name: String, relativePath: String, file: FileRecord? = nil, children: [MutableNode] = []) {
        self.name = name
        self.relativePath = relativePath
        self.file = file
        self.children = children
    }

    func folder(named name: String, relativePath: String) -> MutableNode {
        if let existing = children.first(where: { $0.file == nil && $0.name == name }) {
            return existing
        }

        let node = MutableNode(name: name, relativePath: relativePath)
        children.append(node)
        return node
    }

    func snapshotChildren() -> [FileTreeNode] {
        children
            .sorted(by: sortNodes)
            .map { child in
                FileTreeNode(
                    id: child.relativePath,
                    name: child.name,
                    relativePath: child.relativePath,
                    file: child.file,
                    children: child.snapshotChildren(),
                    containsUnread: child.containsUnread
                )
            }
    }

    private func sortNodes(lhs: MutableNode, rhs: MutableNode) -> Bool {
        if (lhs.file == nil) != (rhs.file == nil) {
            return lhs.file == nil
        }

        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }
}
