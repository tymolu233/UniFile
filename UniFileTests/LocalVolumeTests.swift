import XCTest
@testable import UniFile

final class LocalVolumeTests: XCTestCase {
    private var root: URL!
    private var volume: LocalVolume!
    private var path: VirtualPath!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        volume = LocalVolume(rootURL: root)
        path = VirtualPath(locationId: volume.locationId)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func testListCreateRenameAndDelete() async throws {
        try await volume.createDirectory(path: path, name: "Docs")
        let listed = try await volume.list(path: path)
        XCTAssertEqual(listed.map(\.name), ["Docs"])

        let folder = listed[0]
        try "hello".write(to: root.appendingPathComponent("Docs/readme.txt"), atomically: true, encoding: .utf8)
        let children = try await volume.list(path: path.appending("Docs"))
        XCTAssertEqual(children.map(\.name), ["readme.txt"])

        try await volume.rename(path: path.appending("Docs"), item: children[0], to: "notes.txt")
        let renamed = try await volume.list(path: path.appending("Docs"))
        XCTAssertEqual(renamed.map(\.name), ["notes.txt"])

        try await volume.delete(path: path, items: [folder])
        let afterDelete = try await volume.list(path: path)
        XCTAssertTrue(afterDelete.isEmpty)
    }

    func testCopyDirectoryRecursively() async throws {
        try await volume.createDirectory(path: path, name: "Album")
        try "pic".write(to: root.appendingPathComponent("Album/a.txt"), atomically: true, encoding: .utf8)
        let album = FileItem(id: "Album", name: "Album", kind: .directory)
        try await volume.createDirectory(path: path, name: "Backup")
        try await volume.copy(from: path, to: path.appending("Backup"), items: [album])
        let copied = try String(contentsOf: root.appendingPathComponent("Backup/Album/a.txt"), encoding: .utf8)
        XCTAssertEqual(copied, "pic")
    }

    func testMoveFileToAnotherFolder() async throws {
        try await volume.createDirectory(path: path, name: "Inbox")
        try await volume.createDirectory(path: path, name: "Archive")
        try "note".write(to: root.appendingPathComponent("Inbox/todo.txt"), atomically: true, encoding: .utf8)
        let item = FileItem(id: "todo.txt", name: "todo.txt", kind: .file)
        try await volume.move(from: path.appending("Inbox"), to: path.appending("Archive"), items: [item])
        let inbox = try await volume.list(path: path.appending("Inbox"))
        let archive = try await volume.list(path: path.appending("Archive"))
        XCTAssertTrue(inbox.isEmpty)
        XCTAssertEqual(archive.map(\.name), ["todo.txt"])
    }

    func testListThousandFiles() async throws {
        for index in 0..<1000 {
            try Data("x".utf8).write(to: root.appendingPathComponent(String(format: "file-%04d.txt", index)))
        }
        let listed = try await volume.list(path: path)
        XCTAssertEqual(listed.count, 1000)
    }

    func testReadRangeReturnsRequestedBytes() async throws {
        try Data("abcdef".utf8).write(to: root.appendingPathComponent("letters.txt"))
        let item = FileItem(id: "letters.txt", name: "letters.txt", kind: .file, size: 6)
        let data = try await volume.read(path: path, item: item, range: ByteRange(start: 2, endInclusive: 4))
        XCTAssertEqual(String(data: data, encoding: .utf8), "cde")
    }
}
