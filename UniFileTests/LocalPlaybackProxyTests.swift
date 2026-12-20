import XCTest
@testable import UniFile

final class LocalPlaybackProxyTests: XCTestCase {
    func testRangeRequestReturnsPartialContentWithoutReadingWholeFile() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let payload = Data((0..<8_192).map { UInt8($0 % 251) })
        try payload.write(to: root.appendingPathComponent("clip.bin"))
        let volume = LocalVolume(rootURL: root)
        let item = FileItem(id: "clip.bin", name: "clip.bin", kind: .file, size: Int64(payload.count))
        let proxy = LocalPlaybackProxy()
        let url = try await proxy.register(
            volume: volume,
            directory: VirtualPath(locationId: volume.locationId),
            item: item,
            size: Int64(payload.count)
        )
        defer { proxy.stop() }

        var request = URLRequest(url: url)
        request.setValue("bytes=100-199", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        XCTAssertEqual(http.statusCode, 206)
        XCTAssertEqual(http.value(forHTTPHeaderField: "Content-Range"), "bytes 100-199/\(payload.count)")
        XCTAssertEqual(data, payload.subdata(in: 100..<200))
    }
}
