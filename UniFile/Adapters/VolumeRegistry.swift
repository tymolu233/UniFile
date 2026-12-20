import Foundation

final class VolumeRegistry {
    private let documentsURL: URL
    private let connectionStore: ConnectionStore
    private var cache: [UUID: VolumeProtocol] = [:]
    private let lock = NSLock()

    init(documentsURL: URL, connectionStore: ConnectionStore) {
        self.documentsURL = documentsURL
        self.connectionStore = connectionStore
    }

    func volume(for connection: Connection) throws -> VolumeProtocol {
        lock.lock()
        if let cached = cache[connection.id] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let created = try makeVolume(for: connection)
        lock.lock()
        cache[connection.id] = created
        lock.unlock()
        return created
    }

    func invalidate(_ locationId: UUID) {
        lock.lock()
        cache[locationId] = nil
        lock.unlock()
    }

    func remainingSpace(for connection: Connection) -> Int64? {
        guard connection.kind == .localDocuments else { return nil }
        let values = try? documentsURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        if let important = values?.volumeAvailableCapacityForImportantUsage {
            return important
        }
        return values?.volumeAvailableCapacity.map(Int64.init)
    }

    private func makeVolume(for connection: Connection) throws -> VolumeProtocol {
        switch connection.metadata {
        case .localDocuments:
            return LocalVolume(rootURL: documentsURL)
        case .webdav(let metadata):
            let password = try connectionStore.password(for: connection)
            return WebDAVVolume(connection: connection, metadata: metadata, password: password)
        case .smb(let metadata):
            let password = try connectionStore.password(for: connection)
            return try SMBVolume(connection: connection, metadata: metadata, password: password)
        }
    }
}
