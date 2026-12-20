import Combine
import Foundation

final class ConnectionStore: ObservableObject {
    @Published private(set) var connections: [Connection] = []

    private let fileURL: URL
    private let secrets: SecretStore
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(directory: URL, secrets: SecretStore) {
        self.fileURL = directory.appendingPathComponent("connections.json")
        self.secrets = secrets
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        load()
    }

    var locations: [Connection] {
        [Connection.localDocuments] + connections
    }

    func connection(id: UUID) -> Connection? {
        locations.first { $0.id == id }
    }

    func password(for connection: Connection) throws -> String {
        guard !connection.credentialRef.isEmpty else { return "" }
        return try secrets.secret(account: connection.credentialRef)?.password ?? ""
    }

    func save(_ connection: Connection, password: String) throws {
        var next = connections.filter { $0.id != connection.id }
        next.append(connection)
        connections = next.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        if !connection.credentialRef.isEmpty {
            try secrets.setSecret(ConnectionSecret(password: password), account: connection.credentialRef)
        }
        try persist()
    }

    func delete(_ connection: Connection) throws {
        connections.removeAll { $0.id == connection.id }
        if !connection.credentialRef.isEmpty {
            try secrets.delete(account: connection.credentialRef)
        }
        try persist()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            connections = []
            return
        }
        connections = (try? decoder.decode([Connection].self, from: data)) ?? []
    }

    private func persist() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try encoder.encode(connections)
        try data.write(to: fileURL, options: .atomic)
        if let object = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
           object.contains(where: { $0.keys.contains(where: { $0.localizedCaseInsensitiveCompare("password") == .orderedSame }) }) {
            throw UniFileError.operationFailed(L10n.t("error.passwordInConnections"))
        }
    }
}
