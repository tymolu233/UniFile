import Foundation

enum UniFileError: Error, LocalizedError, Equatable {
    case authExpired
    case network(String)
    case notSupported(String)
    case pathNotFound(String)
    case cancelled
    case invalidConnection(String)
    case operationFailed(String)

    var errorDescription: String? {
        switch self {
        case .authExpired:
            return L10n.t("error.authExpired")
        case .network(let message), .notSupported(let message), .pathNotFound(let message),
             .invalidConnection(let message), .operationFailed(let message):
            return message
        case .cancelled:
            return L10n.t("error.cancelled")
        }
    }
}
