import XCTest
@testable import UniFile

final class VirtualPathTests: XCTestCase {
    func testAppendingAndParentStayInsideLocation() {
        let location = UUID()
        let root = VirtualPath(locationId: location)
        let movies = root.appending("Movies")
        let file = movies.appending("Clip.mp4")

        XCTAssertTrue(root.isRoot)
        XCTAssertEqual(file.posixPath, "/Movies/Clip.mp4")
        XCTAssertEqual(file.parent, movies)
        XCTAssertEqual(movies.parent, root)
        XCTAssertEqual(VirtualPath.parse(locationId: location, posixPath: "/Movies/Clip.mp4"), file)
    }

    func testRejectsDotSegments() {
        let location = UUID()
        let path = VirtualPath(locationId: location, components: ["..", "Movies", ".", "A"])
        XCTAssertEqual(path.components, ["Movies", "A"])
    }
}
