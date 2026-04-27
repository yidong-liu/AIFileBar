import Foundation
import UniformTypeIdentifiers

struct FileRecord: Codable, Identifiable, Hashable {
    let id: String
    let path: String
    let fileName: String
    let folderName: String
    let modifiedAt: Date
    let lastReferencedAt: Date
    let fileSize: Int64
    let sourceName: String
    let isModified: Bool
    let lastModifiedEventAt: Date?
    let isImage: Bool
    let isText: Bool
    let isRead: Bool

    init(
        url: URL,
        sourceName: String,
        attributes: [FileAttributeKey: Any],
        lastReferencedAt: Date = Date(),
        isModified: Bool = true,
        lastModifiedEventAt: Date? = nil,
        isRead: Bool = false
    ) {
        let type = UTType(filenameExtension: url.pathExtension)

        id = url.path
        path = url.path
        fileName = url.lastPathComponent
        folderName = url.deletingLastPathComponent().lastPathComponent
        modifiedAt = attributes[.modificationDate] as? Date ?? .distantPast
        self.lastReferencedAt = lastReferencedAt
        fileSize = attributes[.size] as? Int64 ?? 0
        self.sourceName = sourceName
        self.isModified = isModified
        self.lastModifiedEventAt = lastModifiedEventAt
        isImage = type?.conforms(to: .image) ?? false
        isText = type?.conforms(to: .text) ?? false
        self.isRead = isRead
    }

    init(
        id: String,
        path: String,
        fileName: String,
        folderName: String,
        modifiedAt: Date,
        lastReferencedAt: Date,
        fileSize: Int64,
        sourceName: String,
        isModified: Bool,
        lastModifiedEventAt: Date?,
        isImage: Bool,
        isText: Bool,
        isRead: Bool
    ) {
        self.id = id
        self.path = path
        self.fileName = fileName
        self.folderName = folderName
        self.modifiedAt = modifiedAt
        self.lastReferencedAt = lastReferencedAt
        self.fileSize = fileSize
        self.sourceName = sourceName
        self.isModified = isModified
        self.lastModifiedEventAt = lastModifiedEventAt
        self.isImage = isImage
        self.isText = isText
        self.isRead = isRead
    }
}

extension FileRecord {
    var timelineActivityAt: Date {
        lastModifiedEventAt ?? lastReferencedAt
    }

    var modifiedText: String {
        (lastModifiedEventAt ?? modifiedAt).formatted(date: .abbreviated, time: .shortened)
    }

    var timelineActivityText: String {
        timelineActivityAt.formatted(date: .omitted, time: .shortened)
    }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    var referencedText: String {
        lastReferencedAt.formatted(date: .omitted, time: .shortened)
    }
}
