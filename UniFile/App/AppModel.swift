import Combine
import Foundation

struct PlaybackSession: Identifiable {
    let id = UUID()
    let title: String
    let url: URL
    let backend: PlayerBackend
    let recordID: String
    let locationId: UUID
    let virtualPath: String
    let itemId: String
    let startPosition: Double
}

@MainActor
final class AppModel: ObservableObject {
    let documentsURL: URL
    let supportURL: URL
    let cacheURL: URL
    let connectionStore: ConnectionStore
    let settings: SettingsStore
    let history: PlaybackHistoryStore
    let registry: VolumeRegistry
    let proxy = LocalPlaybackProxy()

    @Published var playback: PlaybackSession?
    @Published var errorMessage: String?

    init() {
        let fileManager = FileManager.default
        documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("UniFile", isDirectory: true)
        cacheURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("streams", isDirectory: true)
        try? fileManager.createDirectory(at: supportURL, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: cacheURL, withIntermediateDirectories: true)
        connectionStore = ConnectionStore(directory: supportURL, secrets: KeychainStore())
        settings = SettingsStore()
        history = (try? PlaybackHistoryStore(fileURL: supportURL.appendingPathComponent("history.sqlite"))) ?? {
            try! PlaybackHistoryStore(fileURL: fileManager.temporaryDirectory.appendingPathComponent("unifile-history.sqlite"))
        }()
        registry = VolumeRegistry(documentsURL: documentsURL, connectionStore: connectionStore)
    }

    func volume(for connection: Connection) throws -> VolumeProtocol {
        try registry.volume(for: connection)
    }

    func play(connection: Connection, directory: VirtualPath, item: FileItem) async {
        do {
            let volume = try volume(for: connection)
            let recordID = PlaybackHistoryStore.makeID(locationId: connection.id, path: directory, item: item)
            let start = (try? history.record(id: recordID)?.positionSec) ?? 0
            let url: URL
            if let local = volume as? LocalVolume {
                url = try local.fileURL(path: directory, item: item)
            } else {
                let size: Int64
                if let knownSize = item.size {
                    size = knownSize
                } else {
                    size = try await volume.metadata(path: directory, item: item).size ?? 0
                }
                url = try await proxy.register(volume: volume, directory: directory, item: item, size: size)
            }
            playback = PlaybackSession(
                title: item.name,
                url: url,
                backend: PlayerBackendSelector.select(file: item, preference: settings.playerEngine),
                recordID: recordID,
                locationId: connection.id,
                virtualPath: directory.appending(item.name).posixPath,
                itemId: item.id,
                startPosition: start
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveProgress(session: PlaybackSession, position: Double, duration: Double) {
        let record = PlaybackRecord(
            id: session.recordID,
            locationId: session.locationId,
            virtualPath: session.virtualPath,
            itemId: session.itemId,
            title: session.title,
            positionSec: position,
            durationSec: duration,
            updatedAt: Date()
        )
        try? history.upsert(record)
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheURL)
        try? FileManager.default.createDirectory(at: cacheURL, withIntermediateDirectories: true)
        proxy.stop()
    }
}
