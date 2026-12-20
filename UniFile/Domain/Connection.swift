import Foundation

enum ConnectionKind: String, Codable, Sendable {
    case localDocuments
    case webdav
    case smb
}

struct WebDAVMetadata: Codable, Hashable, Sendable {
    var host: String
    var port: Int
    var useTLS: Bool
    var path: String
    var username: String
    var allowInsecureTLS: Bool
}

struct SMBMetadata: Codable, Hashable, Sendable {
    var host: String
    var share: String
    var domain: String
    var username: String
}

enum ConnectionMetadata: Codable, Hashable, Sendable {
    case localDocuments
    case webdav(WebDAVMetadata)
    case smb(SMBMetadata)
}

struct Connection: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var displayName: String
    var kind: ConnectionKind
    var credentialRef: String
    var metadata: ConnectionMetadata

    static let localDocumentsID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    static var localDocuments: Connection {
        Connection(
            id: localDocumentsID,
            displayName: "本机文档",
            kind: .localDocuments,
            credentialRef: "",
            metadata: .localDocuments
        )
    }
}

struct ConnectionSecret: Codable, Hashable, Sendable {
    var password: String
}
