import Combine
import Foundation

enum TransferKind: String, Sendable {
    case download
    case upload
    case unzip
    case zip
}

enum TransferState: String, Sendable {
    case queued
    case running
    case succeeded
    case failed
}

struct TransferTask: Identifiable, Equatable, Sendable {
    let id: UUID
    var kind: TransferKind
    var title: String
    var state: TransferState
    var progress: Double
    var detail: String?
}

@MainActor
final class TransferService: ObservableObject {
    @Published private(set) var tasks: [TransferTask] = []

    var activeCount: Int {
        tasks.filter { $0.state == .queued || $0.state == .running }.count
    }

    func enqueue(
        kind: TransferKind,
        title: String,
        work: @escaping @MainActor (@escaping @MainActor (Double) -> Void) async throws -> String?
    ) {
        let id = UUID()
        tasks.insert(
            TransferTask(id: id, kind: kind, title: title, state: .queued, progress: 0, detail: nil),
            at: 0
        )
        Task { await run(id: id, work: work) }
    }

    func clearFinished() {
        tasks.removeAll { $0.state == .succeeded || $0.state == .failed }
    }

    private func run(
        id: UUID,
        work: @escaping @MainActor (@escaping @MainActor (Double) -> Void) async throws -> String?
    ) async {
        update(id) { task in
            task.state = .running
            task.progress = 0
        }
        do {
            let detail = try await work { [weak self] value in
                self?.update(id) { task in
                    task.progress = min(max(value, 0), 1)
                }
            }
            update(id) { task in
                task.state = .succeeded
                task.progress = 1
                task.detail = detail
            }
        } catch {
            update(id) { task in
                task.state = .failed
                task.detail = error.localizedDescription
            }
        }
    }

    private func update(_ id: UUID, mutate: (inout TransferTask) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        var task = tasks[index]
        mutate(&task)
        tasks[index] = task
    }
}

enum FileTransfer {
    static func download(
        volume: VolumeProtocol,
        directory: VirtualPath,
        item: FileItem,
        to destination: URL,
        progress: @escaping @MainActor (Double) -> Void
    ) async throws {
        let size = try await resolvedSize(volume: volume, directory: directory, item: item)
        if size > 0, volume.capabilities.contains(.randomAccess) {
            try await writeRanged(volume: volume, directory: directory, item: item, size: size, to: destination, progress: progress)
            return
        }
        await progress(0)
        try await volume.download(path: directory, item: item, to: destination)
        await progress(1)
    }

    static func uniqueDestination(in directory: URL, preferredName: String) throws -> URL {
        let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
        let name = FileName.unique(preferredName, existing: existing)
        return directory.appendingPathComponent(name)
    }

    private static func resolvedSize(volume: VolumeProtocol, directory: VirtualPath, item: FileItem) async throws -> Int64 {
        if let size = item.size, size > 0 { return size }
        return try await volume.metadata(path: directory, item: item).size ?? 0
    }

    private static func writeRanged(
        volume: VolumeProtocol,
        directory: VirtualPath,
        item: FileItem,
        size: Int64,
        to destination: URL,
        progress: @escaping @MainActor (Double) -> Void
    ) async throws {
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }
        let chunk: Int64 = 256 * 1024
        var offset: Int64 = 0
        while offset < size {
            let end = min(offset + chunk - 1, size - 1)
            let data = try await volume.read(
                path: directory,
                item: item,
                range: ByteRange(start: offset, endInclusive: end)
            )
            if data.isEmpty { break }
            try handle.write(contentsOf: data)
            offset += Int64(data.count)
            await progress(Double(offset) / Double(size))
        }
        if offset == 0, size > 0 {
            throw UniFileError.operationFailed(L10n.t("error.emptyDownload"))
        }
    }
}
