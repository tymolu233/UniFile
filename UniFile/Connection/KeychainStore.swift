import Foundation
import Security

protocol SecretStore: Sendable {
    func setSecret(_ secret: ConnectionSecret, account: String) throws
    func secret(account: String) throws -> ConnectionSecret?
    func delete(account: String) throws
}

final class KeychainStore: SecretStore, @unchecked Sendable {
    private let service = "com.tymolu233.unifile"

    func setSecret(_ secret: ConnectionSecret, account: String) throws {
        let data = try JSONEncoder().encode(secret)
        try delete(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw UniFileError.operationFailed(L10n.t("error.keychainWrite"))
        }
    }

    func secret(account: String) throws -> ConnectionSecret? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else {
            throw UniFileError.operationFailed(L10n.t("error.keychainRead"))
        }
        return try JSONDecoder().decode(ConnectionSecret.self, from: data)
    }

    func delete(account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw UniFileError.operationFailed(L10n.t("error.keychainDelete"))
        }
    }
}

final class InMemorySecretStore: SecretStore, @unchecked Sendable {
    private var storage: [String: ConnectionSecret] = [:]
    private let lock = NSLock()

    func setSecret(_ secret: ConnectionSecret, account: String) throws {
        lock.lock(); defer { lock.unlock() }
        storage[account] = secret
    }

    func secret(account: String) throws -> ConnectionSecret? {
        lock.lock(); defer { lock.unlock() }
        return storage[account]
    }

    func delete(account: String) throws {
        lock.lock(); defer { lock.unlock() }
        storage[account] = nil
    }
}
