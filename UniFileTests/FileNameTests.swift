import XCTest
@testable import UniFile

final class FileNameTests: XCTestCase {
    func testUniqueNameAddsNumericSuffix() {
        XCTAssertEqual(FileName.unique("clip.mp4", existing: ["clip.mp4"]), "clip 2.mp4")
        XCTAssertEqual(FileName.unique("clip.mp4", existing: ["clip.mp4", "clip 2.mp4"]), "clip 3.mp4")
        XCTAssertEqual(FileName.unique("Notes", existing: []), "Notes")
    }

    func testDuplicateNameUsesCopyThenUnique() {
        let file = FileItem(id: "a", name: "a.txt", kind: .file)
        XCTAssertEqual(FileName.duplicate(of: file, existing: ["a.txt"]), "a copy.txt")
        XCTAssertEqual(FileName.duplicate(of: file, existing: ["a.txt", "a copy.txt"]), "a copy 2.txt")
    }
}
