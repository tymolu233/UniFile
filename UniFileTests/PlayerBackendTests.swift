import XCTest
@testable import UniFile

final class PlayerBackendTests: XCTestCase {
    func testAutoUsesSystemPlayerForMP4AndMPVForMKV() {
        let mp4 = FileItem(id: "1", name: "a.mp4", kind: .file)
        let mkv = FileItem(id: "2", name: "b.mkv", kind: .file)
        XCTAssertEqual(PlayerBackendSelector.select(file: mp4, preference: .auto), .avPlayer)
        XCTAssertEqual(PlayerBackendSelector.select(file: mkv, preference: .auto), .mpv)
        XCTAssertEqual(PlayerBackendSelector.select(file: mp4, preference: .mpv), .mpv)
    }
}
