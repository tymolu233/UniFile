import Foundation

final class VolumeRegistry {
    private let documentsURL: URL
    private let connectionStore: ConnectionStore

    init(documentsURL: URL, connectionStore: ConnectionStore) {
        self.documentsURL = documentsURL
        self.connectionStore = connectionStore
    }

    func volume(for connection: Connection) throws -> VolumeProtocol {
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
