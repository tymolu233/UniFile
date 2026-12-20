import XCTest
@testable import UniFile

final class FileListingTests: XCTestCase {
    func testHidesDotFilesAndSortsFoldersFirstByName() {
        let items = [
            FileItem(id: "b", name: "b.txt", kind: .file, size: 2),
            FileItem(id: "dir", name: "Folder", kind: .directory),
            FileItem(id: "hidden", name: ".secret", kind: .file),
            FileItem(id: "a", name: "a.txt", kind: .file, size: 1)
        ]
        var preferences = ListingPreferences()
        preferences.showHiddenFiles = false
        preferences.sortKey = .name
        preferences.sortAscending = true
        preferences.foldersFirst = true

        let listed = FileListing.apply(items, preferences: preferences)
        XCTAssertEqual(listed.map(\.name), ["Folder", "a.txt", "b.txt"])
    }

    func testDisplayNameCanHideExtension() {
        let item = FileItem(id: "1", name: "Clip.mp4", kind: .file)
        XCTAssertEqual(item.displayName(showExtension: false), "Clip")
        XCTAssertEqual(item.displayName(showExtension: true), "Clip.mp4")
    }
}
