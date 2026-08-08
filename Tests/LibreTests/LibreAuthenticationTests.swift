import XCTest
@testable import Libre

final class LibreAuthenticationTests: XCTestCase {
    func test_hashedUserID() {
        let authentication = LibreAuthentication(
            token: "token",
            expirationDate: .distantFuture,
            userID: "abc"
        )

        // SHA-256("abc")
        XCTAssertEqual(
            authentication.hashedUserID,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
    }

    func test_isExpired() {
        var authentication = LibreAuthentication(
            token: "token",
            expirationDate: .distantFuture,
            userID: "abc"
        )

        XCTAssertFalse(authentication.isExpired)

        authentication.expirationDate = .distantPast
        XCTAssertTrue(authentication.isExpired)
    }

    func test_roundTripsThroughCodable() throws {
        let authentication = LibreAuthentication(
            token: "a.b.c",
            expirationDate: Date(timeIntervalSince1970: 1687236253),
            userID: "12345",
            region: .germany
        )

        let data = try JSONEncoder().encode(authentication)
        let decoded = try JSONDecoder().decode(LibreAuthentication.self, from: data)

        XCTAssertEqual(decoded, authentication)
    }
}
