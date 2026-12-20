import XCTest
@testable import UniFile

final class PlaybackHistoryStoreTests: XCTestCase {
    func testRestoreSavedPosition() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).sqlite")
        let store = try PlaybackHistoryStore(fileURL: url)
        let location = UUID()
        let record = PlaybackRecord(
            id: "clip",
            locationId: location,
            virtualPath: "/Movies/Clip.mp4",
            itemId: "Clip.mp4",
            title: "Clip.mp4",
            positionSec: 42,
            durationSec: 100,
            updatedAt: Date()
        )
        try store.upsert(record)
        let loaded = try store.record(id: "clip")
        XCTAssertEqual(loaded?.positionSec, 42)
        XCTAssertEqual(try store.continueWatching().map(\.id), ["clip"])

        try store.delete(id: "clip")
        XCTAssertNil(try store.record(id: "clip"))
        try store.upsert(record)
        try store.clear()
        XCTAssertTrue(try store.all().isEmpty)
    }
}
