import Foundation

enum PlayerBackend: String, Sendable {
    case avPlayer
    case mpv
}

enum PlayerBackendSelector {
    static let systemExtensions: Set<String> = ["mp4", "mov", "m4v", "mp3", "aac", "m4a", "wav"]

    static func select(file: FileItem, preference: PlayerEnginePreference) -> PlayerBackend {
        switch preference {
        case .system:
            return .avPlayer
        case .mpv:
            return .mpv
        case .auto:
            return systemExtensions.contains(file.fileExtension) ? .avPlayer : .mpv
        }
    }
}
