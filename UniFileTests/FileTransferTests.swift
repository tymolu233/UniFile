import XCTest
@testable import UniFile

final class FileTransferTests: XCTestCase {
    func testRangedDownloadWritesWholeLocalFileAndAvoidsOverwrite() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let payload = Data((0..<1024).map { UInt8($0 % 251) })
        try payload.write(to: root.appendingPathComponent("clip.bin"))
        try Data("old".utf8).write(to: root.appendingPathComponent("saved.bin"))

        let volume = LocalVolume(rootURL: root)
        let item = FileItem(id: "clip.bin", name: "clip.bin", kind: .file, size: Int64(payload.count))
        let destination = try FileTransfer.uniqueDestination(in: root, preferredName: "saved.bin")
        XCTAssertEqual(destination.lastPathComponent, "saved 2.bin")

        try await FileTransfer.download(
            volume: volume,
            directory: VirtualPath(locationId: volume.locationId),
            item: item,
            to: destination
        ) { _ in }

        XCTAssertEqual(try Data(contentsOf: destination), payload)
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("saved.bin"), encoding: .utf8), "old")
    }
}
