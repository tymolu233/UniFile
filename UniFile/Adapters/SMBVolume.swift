import Foundation
import AMSMB2

final class SMBVolume: VolumeProtocol, @unchecked Sendable {
    let locationId: UUID
    let displayName: String
    let capabilities: VolumeCapabilities = [.list, .read, .write, .randomAccess]

    private let metadata: SMBMetadata
    private let password: String
    private let manager: SMB2Manager

    init(connection: Connection, metadata: SMBMetadata, password: String) throws {
        self.locationId = connection.id
        self.displayName = connection.displayName
        self.metadata = metadata
        self.password = password
        guard let url = URL(string: "smb://\(metadata.host)") else {
            throw UniFileError.invalidConnection(L10n.t("error.invalidSMB"))
        }
        let credential = URLCredential(user: metadata.username, password: password, persistence: .forSession)
        guard let manager = SMB2Manager(url: url, domain: metadata.domain, credential: credential) else {
            throw UniFileError.invalidConnection(L10n.t("error.smbClient"))
        }
        self.manager = manager
    }

    func list(path: VirtualPath) async throws -> [FileItem] {
        try await connect()
        let entries = try await manager.contentsOfDirectory(atPath: smbPath(path))
        return entries.compactMap { entry in
            guard let name = entry[.nameKey] as? String, name != ".", name != ".." else { return nil }
            let type = entry[.fileResourceTypeKey] as? URLFileResourceType
            let kind: FileItem.Kind = type == .directory ? .directory : .file
            let size = (entry[.fileSizeKey] as? NSNumber)?.int64Value
            return FileItem(
                id: name,
                name: name.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
                kind: kind,
                size: size,
                modifiedAt: entry[.contentModificationDateKey] as? Date,
                createdAt: entry[.creationDateKey] as? Date
            )
        }
    }

    func metadata(path: VirtualPath, item: FileItem) async throws -> FileMetadata {
        try await connect()
        let attributes = try await manager.attributesOfItem(atPath: smbPath(childPath(of: path, item: item)))
        let type = attributes[.fileResourceTypeKey] as? URLFileResourceType
        return FileMetadata(
            size: (attributes[.fileSizeKey] as? NSNumber)?.int64Value,
            modifiedAt: attributes[.contentModificationDateKey] as? Date,
            createdAt: attributes[.creationDateKey] as? Date,
            isDirectory: type == .directory
        )
    }

    func read(path: VirtualPath, item: FileItem, range: ByteRange?) async throws -> Data {
        try await connect()
        let smbRange: Range<Int64>?
        if let range {
            let endExclusive: Int64
            if let end = range.endInclusive {
                endExclusive = end + 1
            } else {
                let attributes = try await manager.attributesOfItem(atPath: smbPath(childPath(of: path, item: item)))
                endExclusive = (attributes[.fileSizeKey] as? NSNumber)?.int64Value ?? range.start
            }
            smbRange = range.start..<max(endExclusive, range.start)
        } else {
            smbRange = nil
        }
        return try await manager.contents(atPath: smbPath(childPath(of: path, item: item)), range: smbRange, progress: nil)
    }

    func createDirectory(path: VirtualPath, name: String) async throws {
        try await connect()
        try await manager.createDirectory(atPath: smbPath(path.appending(name)))
    }

    func delete(path: VirtualPath, items: [FileItem]) async throws {
        try await connect()
        for item in items {
            try await manager.removeItem(atPath: smbPath(childPath(of: path, item: item)))
        }
    }

    func rename(path: VirtualPath, item: FileItem, to newName: String) async throws {
        try await connect()
        try await manager.moveItem(atPath: smbPath(childPath(of: path, item: item)), toPath: smbPath(path.appending(newName)))
    }

    func move(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        try await connect()
        for item in items {
            try await manager.moveItem(
                atPath: smbPath(childPath(of: from, item: item)),
                toPath: smbPath(to.appending(item.name))
            )
        }
    }

    func copy(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        try await connect()
        for item in items {
            try await manager.copyItem(
                atPath: smbPath(childPath(of: from, item: item)),
                toPath: smbPath(to.appending(item.name)),
                recursive: item.isDirectory,
                progress: nil
            )
        }
    }

    func upload(path: VirtualPath, localURL: URL) async throws {
        try await connect()
        try await manager.uploadItem(at: localURL, toPath: smbPath(path.appending(localURL.lastPathComponent)), progress: nil)
    }

    func download(path: VirtualPath, item: FileItem, to localURL: URL) async throws {
        try await connect()
        try await manager.downloadItem(atPath: smbPath(childPath(of: path, item: item)), to: localURL, progress: nil)
    }

    private func connect() async throws {
        try await manager.connectShare(name: metadata.share)
    }

    private func smbPath(_ path: VirtualPath) -> String {
        path.components.isEmpty ? "/" : "/" + path.components.joined(separator: "/")
    }
}
