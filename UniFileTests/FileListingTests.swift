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

    func testSortsBySizeDateAndTypeDescending() {
        let older = Date(timeIntervalSince1970: 10)
        let newer = Date(timeIntervalSince1970: 20)
        let items = [
            FileItem(id: "b", name: "b.mov", kind: .file, size: 2, modifiedAt: older),
            FileItem(id: "a", name: "a.mp4", kind: .file, size: 9, modifiedAt: newer)
        ]
        var preferences = ListingPreferences()
        preferences.foldersFirst = false
        preferences.sortAscending = false

        preferences.sortKey = .size
        XCTAssertEqual(FileListing.apply(items, preferences: preferences).map(\.name), ["a.mp4", "b.mov"])

        preferences.sortKey = .date
        XCTAssertEqual(FileListing.apply(items, preferences: preferences).map(\.name), ["a.mp4", "b.mov"])

        preferences.sortKey = .type
        XCTAssertEqual(FileListing.apply(items, preferences: preferences).map(\.name), ["a.mp4", "b.mov"])
    }

    func testSearchFiltersByName() {
        let items = [
            FileItem(id: "a", name: "Holiday.mp4", kind: .file),
            FileItem(id: "b", name: "notes.txt", kind: .file)
        ]
        let listed = FileListing.apply(items, preferences: ListingPreferences(), query: "holi")
        XCTAssertEqual(listed.map(\.name), ["Holiday.mp4"])
    }

    func testDisplayNameCanHideExtension() {
        let item = FileItem(id: "1", name: "Clip.mp4", kind: .file)
        XCTAssertEqual(item.displayName(showExtension: false), "Clip")
        XCTAssertEqual(item.displayName(showExtension: true), "Clip.mp4")
    }
}
