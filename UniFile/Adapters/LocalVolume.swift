import Foundation

final class LocalVolume: VolumeProtocol, @unchecked Sendable {
    let locationId: UUID
    let displayName: String
    let capabilities: VolumeCapabilities = [.list, .read, .write, .randomAccess]
    private let rootURL: URL
    private let fileManager: FileManager

    init(locationId: UUID = Connection.localDocumentsID, displayName: String = "本机文档", rootURL: URL, fileManager: FileManager = .default) {
        self.locationId = locationId
        self.displayName = displayName
        self.rootURL = rootURL
        self.fileManager = fileManager
    }

    func list(path: VirtualPath) async throws -> [FileItem] {
        let url = try resolve(path)
        let urls = try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey, .isSymbolicLinkKey],
            options: []
        )
        return try urls.map { itemURL in
            let values = try itemURL.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey, .isSymbolicLinkKey])
            let kind: FileItem.Kind
            if values.isSymbolicLink == true {
                kind = .symlink
            } else if values.isDirectory == true {
                kind = .directory
            } else {
                kind = .file
            }
            return FileItem(
                id: itemURL.lastPathComponent,
                name: itemURL.lastPathComponent,
                kind: kind,
                size: values.fileSize.map(Int64.init),
                modifiedAt: values.contentModificationDate,
                createdAt: values.creationDate
            )
        }
    }

    func metadata(path: VirtualPath, item: FileItem) async throws -> FileMetadata {
        let url = try resolve(childPath(of: path, item: item))
        let values = try url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey])
        return FileMetadata(
            size: values.fileSize.map(Int64.init),
            modifiedAt: values.contentModificationDate,
            createdAt: values.creationDate,
            isDirectory: values.isDirectory == true
        )
    }

    func read(path: VirtualPath, item: FileItem, range: ByteRange?) async throws -> Data {
        let url = try resolve(childPath(of: path, item: item))
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        if let range {
            try handle.seek(toOffset: UInt64(range.start))
            if let end = range.endInclusive {
                let length = Int(end - range.start + 1)
                return handle.readData(ofLength: max(length, 0))
            }
        }
        return handle.readDataToEndOfFile()
    }

    func createDirectory(path: VirtualPath, name: String) async throws {
        let url = try resolve(path).appendingPathComponent(name, isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: false)
    }

    func delete(path: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            try fileManager.removeItem(at: try resolve(childPath(of: path, item: item)))
        }
    }

    func rename(path: VirtualPath, item: FileItem, to newName: String) async throws {
        let source = try resolve(childPath(of: path, item: item))
        let destination = try resolve(path).appendingPathComponent(newName)
        try fileManager.moveItem(at: source, to: destination)
    }

    func move(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            let source = try resolve(childPath(of: from, item: item))
            let destination = try resolve(to).appendingPathComponent(item.name)
            try fileManager.moveItem(at: source, to: destination)
        }
    }

    func copy(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            let source = try resolve(childPath(of: from, item: item))
            let destination = try resolve(to).appendingPathComponent(item.name)
            try fileManager.copyItem(at: source, to: destination)
        }
    }

    func upload(path: VirtualPath, localURL: URL) async throws {
        let destination = try resolve(path).appendingPathComponent(localURL.lastPathComponent)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: localURL, to: destination)
    }

    func download(path: VirtualPath, item: FileItem, to localURL: URL) async throws {
        let source = try resolve(childPath(of: path, item: item))
        if fileManager.fileExists(atPath: localURL.path) {
            try fileManager.removeItem(at: localURL)
        }
        try fileManager.copyItem(at: source, to: localURL)
    }

    func fileURL(path: VirtualPath, item: FileItem) throws -> URL {
        try resolve(childPath(of: path, item: item))
    }

    func localFileURL(path: VirtualPath, item: FileItem) -> URL? {
        try? fileURL(path: path, item: item)
    }

    func localDirectoryURL(path: VirtualPath) -> URL? {
        try? resolve(path)
    }

    private func resolve(_ path: VirtualPath) throws -> URL {
        var url = rootURL
        for component in path.components {
            url.appendPathComponent(component)
        }
        let standardized = url.standardizedFileURL
        let root = rootURL.standardizedFileURL
        guard standardized.path == root.path || standardized.path.hasPrefix(root.path + "/") else {
            throw UniFileError.pathNotFound(path.posixPath)
        }
        return standardized
    }
}
