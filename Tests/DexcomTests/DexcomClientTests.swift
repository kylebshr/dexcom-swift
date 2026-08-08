import XCTest
@testable import Dexcom
@testable import CGMKit

final class DexcomClientTests: XCTestCase {
    private let accountID = UUID(uuidString: "D89443D2-327C-4A6F-89E5-496BBB0317DB")!
    private let sessionID = UUID(uuidString: "12345678-1234-1234-1234-123456789012")!

    private var session: DexcomSession {
        DexcomSession(accountID: accountID, sessionID: sessionID)
    }

    // Newest first, as the Share API returns them.
    private let readingsSuccess = """
    [
        {"Value": 105, "Trend": "FortyFiveUp", "WT": "/Date(1687236553000)/"},
        {"Value": 100, "Trend": "Flat", "WT": "/Date(1687236253000)/"}
    ]
    """

    func test_createsSessionWhenMissing() async throws {
        let transport = StubTransport()
        let sessions = Recorder<DexcomSession>()

        transport.enqueue(json: #""\#(accountID.uuidString)""#)
        transport.enqueue(json: #""\#(sessionID.uuidString)""#)
        transport.enqueue(json: readingsSuccess)

        let client = DexcomClient(
            username: "user",
            password: "pass",
            accountLocation: .usa,
            transport: transport,
            onSessionChange: { sessions.record($0) }
        )

        let readings = try await client.getGlucoseReadings()

        // Sorted oldest first regardless of API order.
        XCTAssertEqual(readings.map(\.value), [100, 105])
        XCTAssertEqual(readings.first?.trend, .flat)
        XCTAssertEqual(readings.first?.date, Date(timeIntervalSince1970: 1687236253))

        XCTAssertEqual(sessions.values, [session])

        XCTAssertEqual(
            transport.requests.map(\.url?.path),
            [
                "/ShareWebServices/Services/General/AuthenticatePublisherAccount",
                "/ShareWebServices/Services/General/LoginPublisherAccountById",
                "/ShareWebServices/Services/Publisher/ReadPublisherLatestGlucoseValues",
            ]
        )
    }

    func test_invalidSessionRetriesWithFreshSession() async throws {
        let transport = StubTransport()

        transport.enqueue(json: #"{"Code": "SessionNotValid", "Message": "Session ID is invalid"}"#)
        transport.enqueue(json: #""\#(accountID.uuidString)""#)
        transport.enqueue(json: #""\#(sessionID.uuidString)""#)
        transport.enqueue(json: readingsSuccess)

        let client = DexcomClient(
            username: "user",
            password: "pass",
            existingSession: session,
            accountLocation: .usa,
            transport: transport
        )

        let readings = try await client.getGlucoseReadings()

        XCTAssertEqual(readings.count, 2)
        XCTAssertEqual(transport.requests.count, 4)
    }

    func test_rateLimitDoesNotReauthenticate() async throws {
        let transport = StubTransport()
        transport.enqueue(statusCode: 429, json: #"{"Code": "InvalidArgument", "Message": "Rate limited"}"#)

        let client = DexcomClient(
            username: "user",
            password: "pass",
            existingSession: session,
            accountLocation: .usa,
            transport: transport
        )

        do {
            _ = try await client.getGlucoseReadings()
            XCTFail("Expected an error")
        } catch let error as DexcomError {
            XCTAssertEqual(error.httpResponse?.statusCode, 429)
            XCTAssertFalse(error.indicatesInvalidSession)
        }

        // A rate-limited request must not trigger a re-login.
        XCTAssertEqual(transport.requests.count, 1)
    }

    func test_sessionRoundTripsThroughCodable() throws {
        let data = try JSONEncoder().encode(session)
        let decoded = try JSONDecoder().decode(DexcomSession.self, from: data)
        XCTAssertEqual(decoded, session)
    }
}
