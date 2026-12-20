import Foundation

enum ConnectionValidator {
    static func webDAV(displayName: String, host: String, port: Int, path: String) throws {
        try requireHost(host)
        guard (1...65535).contains(port) else {
            throw UniFileError.invalidConnection(L10n.t("error.invalidPort"))
        }
        _ = displayName
        _ = path
    }

    static func smb(displayName: String, host: String, share: String) throws {
        try requireHost(host)
        if share.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw UniFileError.invalidConnection(L10n.t("error.missingShare"))
        }
        _ = displayName
    }

    private static func requireHost(_ host: String) throws {
        if host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw UniFileError.invalidConnection(L10n.t("error.missingHost"))
        }
    }
}
