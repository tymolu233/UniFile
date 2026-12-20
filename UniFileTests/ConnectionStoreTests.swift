import XCTest
@testable import UniFile

final class ConnectionStoreTests: XCTestCase {
    func testPasswordStaysOutOfConnectionsFile() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let secrets = InMemorySecretStore()
        let store = ConnectionStore(directory: directory, secrets: secrets)
        let id = UUID()
        let connection = Connection(
            id: id,
            displayName: "NAS",
            kind: .webdav,
            credentialRef: "conn.\(id.uuidString)",
            metadata: .webdav(WebDAVMetadata(host: "nas.local", port: 5005, useTLS: false, path: "/", username: "user", allowInsecureTLS: false))
        )
        try store.save(connection, password: "super-secret")

        let json = try String(contentsOf: directory.appendingPathComponent("connections.json"), encoding: .utf8)
        XCTAssertFalse(json.contains("super-secret"))
        XCTAssertEqual(try store.password(for: connection), "super-secret")
    }
}
