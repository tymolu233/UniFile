import XCTest
@testable import UniFile

final class SettingsStoreTests: XCTestCase {
    func testListingAndEnginePersistAcrossInstances() {
        let suite = "unifile.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SettingsStore(defaults: defaults)
        store.listing.showHiddenFiles = true
        store.listing.showExtensions = false
        store.listing.sortKey = .size
        store.listing.iconView = true
        store.playerEngine = .mpv
        store.lastTab = 2

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.listing.showHiddenFiles)
        XCTAssertFalse(reloaded.listing.showExtensions)
        XCTAssertEqual(reloaded.listing.sortKey, .size)
        XCTAssertTrue(reloaded.listing.iconView)
        XCTAssertEqual(reloaded.playerEngine, .mpv)
        XCTAssertEqual(reloaded.lastTab, 2)
    }
}
