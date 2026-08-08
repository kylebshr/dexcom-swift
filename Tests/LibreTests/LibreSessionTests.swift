import XCTest
@testable import Libre

final class LibreSessionTests: XCTestCase {
    func test_hashedUserID() {
        let session = LibreSession(
            token: "token",
            expirationDate: .distantFuture,
            userID: "abc"
        )

        // SHA-256("abc")
        XCTAssertEqual(
            session.hashedUserID,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
    }

    func test_isExpired() {
        var session = LibreSession(
            token: "token",
            expirationDate: .distantFuture,
            userID: "abc"
        )

        XCTAssertFalse(session.isExpired)

        session.expirationDate = .distantPast
        XCTAssertTrue(session.isExpired)
    }

    func test_roundTripsThroughCodable() throws {
        let session = LibreSession(
            token: "a.b.c",
            expirationDate: Date(timeIntervalSince1970: 1687236253),
            userID: "12345",
            region: .germany,
            patientID: "patient-1"
        )

        let data = try JSONEncoder().encode(session)
        let decoded = try JSONDecoder().decode(LibreSession.self, from: data)

        XCTAssertEqual(decoded, session)
    }
}
