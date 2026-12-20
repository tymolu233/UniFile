import XCTest
@testable import UniFile

final class ConnectionValidatorTests: XCTestCase {
    func testRejectsEmptyHostAndShare() {
        XCTAssertThrowsError(try ConnectionValidator.webDAV(displayName: "NAS", host: "  ", port: 5005, path: "/"))
        XCTAssertThrowsError(try ConnectionValidator.smb(displayName: "NAS", host: "nas.local", share: ""))
        XCTAssertNoThrow(try ConnectionValidator.webDAV(displayName: "NAS", host: "nas.local", port: 5005, path: "/dav"))
        XCTAssertNoThrow(try ConnectionValidator.smb(displayName: "NAS", host: "nas.local", share: "Media"))
    }
}
