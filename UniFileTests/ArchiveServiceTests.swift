import XCTest
@testable import UniFile

final class ArchiveServiceTests: XCTestCase {
    func testUnzipWritesFilesIntoDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let source = root.appendingPathComponent("hello.txt")
        try "hello zip".write(to: source, atomically: true, encoding: .utf8)
        let archive = root.appendingPathComponent("pack.zip")
        try ArchiveService.zip(items: [source], to: archive)

        let destination = root.appendingPathComponent("out", isDirectory: true)
        try ArchiveService.unzip(archiveURL: archive, to: destination)
        let extracted = try String(contentsOf: destination.appendingPathComponent("hello.txt"), encoding: .utf8)
        XCTAssertEqual(extracted, "hello zip")
    }
}
