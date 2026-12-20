import Foundation

struct FileItem: Identifiable, Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable {
        case directory, file, symlink, unknown
    }

    let id: String
    let name: String
    let kind: Kind
    let size: Int64?
    let modifiedAt: Date?
    let createdAt: Date?
    let mimeHint: String?
    let extras: [String: String]

    init(
        id: String,
        name: String,
        kind: Kind,
        size: Int64? = nil,
        modifiedAt: Date? = nil,
        createdAt: Date? = nil,
        mimeHint: String? = nil,
        extras: [String: String] = [:]
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.size = size
        self.modifiedAt = modifiedAt
        self.createdAt = createdAt
        self.mimeHint = mimeHint
        self.extras = extras
    }

    var isDirectory: Bool { kind == .directory }

    var fileExtension: String {
        (name as NSString).pathExtension.lowercased()
    }

    var isHidden: Bool { name.hasPrefix(".") }

    var isVideo: Bool {
        ["mp4", "mov", "m4v", "mkv", "avi", "flv", "webm", "ts", "m2ts", "wmv"].contains(fileExtension)
    }

    var isAudio: Bool {
        ["mp3", "aac", "flac", "wav", "m4a", "ogg", "opus"].contains(fileExtension)
    }

    var isArchive: Bool { fileExtension == "zip" }

    var isImage: Bool {
        ["jpg", "jpeg", "png", "gif", "heic", "heif", "webp", "bmp", "tif", "tiff"].contains(fileExtension)
    }

    var isPreviewable: Bool {
        isImage || ["txt", "md", "json", "xml", "csv", "log", "rtf", "pdf", "html", "htm"].contains(fileExtension)
    }

    func displayName(showExtension: Bool) -> String {
        if showExtension || isDirectory { return name }
        let base = (name as NSString).deletingPathExtension
        return base.isEmpty ? name : base
    }
}

struct FileMetadata: Hashable, Sendable {
    var size: Int64?
    var modifiedAt: Date?
    var createdAt: Date?
    var isDirectory: Bool
}

struct ByteRange: Hashable, Sendable {
    var start: Int64
    var endInclusive: Int64?

    var httpHeaderValue: String {
        if let endInclusive {
            return "bytes=\(start)-\(endInclusive)"
        }
        return "bytes=\(start)-"
    }
}
