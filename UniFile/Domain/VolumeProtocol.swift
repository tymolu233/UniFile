import Foundation

struct VolumeCapabilities: OptionSet, Sendable {
    let rawValue: UInt32
    static let list = Self(rawValue: 1 << 0)
    static let read = Self(rawValue: 1 << 1)
    static let write = Self(rawValue: 1 << 2)
    static let randomAccess = Self(rawValue: 1 << 3)
}

protocol VolumeProtocol: Sendable {
    var locationId: UUID { get }
    var displayName: String { get }
    var capabilities: VolumeCapabilities { get }

    func list(path: VirtualPath) async throws -> [FileItem]
    func metadata(path: VirtualPath, item: FileItem) async throws -> FileMetadata
    func read(path: VirtualPath, item: FileItem, range: ByteRange?) async throws -> Data
    func createDirectory(path: VirtualPath, name: String) async throws
    func delete(path: VirtualPath, items: [FileItem]) async throws
    func rename(path: VirtualPath, item: FileItem, to newName: String) async throws
    func move(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws
    func copy(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws
    func upload(path: VirtualPath, localURL: URL) async throws
    func download(path: VirtualPath, item: FileItem, to localURL: URL) async throws
    func localFileURL(path: VirtualPath, item: FileItem) -> URL?
    func localDirectoryURL(path: VirtualPath) -> URL?
}

extension VolumeProtocol {
    func childPath(of path: VirtualPath, item: FileItem) -> VirtualPath {
        path.appending(item.name)
    }

    func localFileURL(path: VirtualPath, item: FileItem) -> URL? { nil }
    func localDirectoryURL(path: VirtualPath) -> URL? { nil }
}
