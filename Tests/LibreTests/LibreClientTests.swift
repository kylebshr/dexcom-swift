import XCTest
@testable import Libre
@testable import CGMKit

final class LibreClientTests: XCTestCase {
    private let session = LibreSession(
        token: "existing.token",
        expirationDate: .distantFuture,
        userID: "user-1",
        patientID: "patient-1"
    )

    private func loginSuccess(token: String = "fresh.token") -> String {
        """
        {
            "status": 0,
            "data": {
                "user": {"id": "user-1", "country": "US"},
                "authTicket": {"token": "\(token)", "expires": 32503680000, "duration": 15552000000}
            }
        }
        """
    }

    private let graphSuccess = """
    {
        "status": 0,
        "data": {
            "connection": {
                "patientId": "patient-1",
                "glucoseMeasurement": {"FactoryTimestamp": "6/20/2023 4:44:13 AM", "ValueInMgPerDl": 125, "TrendArrow": 3, "isHigh": false, "isLow": false}
            },
            "graphData": [
                {"FactoryTimestamp": "6/20/2023 4:30:00 AM", "ValueInMgPerDl": 130, "isHigh": false, "isLow": false},
                {"FactoryTimestamp": "6/20/2023 4:15:00 AM", "ValueInMgPerDl": 135, "isHigh": false, "isLow": false}
            ]
        }
    }
    """

    func test_createSessionFollowsRegionalRedirect() async throws {
        let transport = StubTransport()
        let sessions = Recorder<LibreSession>()

        transport.enqueue(json: #"{"status": 0, "data": {"redirect": true, "region": "de"}}"#)
        transport.enqueue(json: loginSuccess())

        let client = LibreClient(
            email: "a@b.com",
            password: "pass",
            transport: transport,
            onSessionChange: { sessions.record($0) }
        )

        let session = try await client.createSession()

        XCTAssertEqual(session.region, .germany)
        XCTAssertEqual(session.token, "fresh.token")
        XCTAssertEqual(sessions.values, [session])

        XCTAssertEqual(
            transport.requests.map(\.url?.absoluteString),
            [
                "https://api.libreview.io/llu/auth/login",
                "https://api-de.libreview.io/llu/auth/login",
            ]
        )

        let first = transport.requests[0]
        XCTAssertEqual(first.value(forHTTPHeaderField: "product"), "llu.ios")
        XCTAssertEqual(first.value(forHTTPHeaderField: "version"), LibreClient.defaultVersion)
    }

    func test_createSessionAcceptsTermsStep() async throws {
        let transport = StubTransport()

        transport.enqueue(json: """
        {
            "status": 4,
            "data": {
                "step": {"type": "tou"},
                "user": {"id": "user-1"},
                "authTicket": {"token": "partial.token", "expires": 32503680000, "duration": 3600000}
            }
        }
        """)
        transport.enqueue(json: loginSuccess(token: "final.token"))

        let client = LibreClient(email: "a@b.com", password: "pass", transport: transport)
        let session = try await client.createSession()

        XCTAssertEqual(session.token, "final.token")

        let accept = transport.requests[1]
        XCTAssertEqual(accept.url?.absoluteString, "https://api.libreview.io/auth/continue/tou")
        XCTAssertEqual(accept.value(forHTTPHeaderField: "Authorization"), "Bearer partial.token")
    }

    func test_readingsResolvePatientFromConnections() async throws {
        let transport = StubTransport()
        let sessions = Recorder<LibreSession>()

        transport.enqueue(json: """
        {"status": 0, "data": [{"patientId": "patient-1", "firstName": "Kyle"}]}
        """)
        transport.enqueue(json: graphSuccess)

        var session = session
        session.patientID = nil

        let client = LibreClient(
            email: "a@b.com",
            password: "pass",
            existingSession: session,
            transport: transport,
            onSessionChange: { sessions.record($0) }
        )

        let readings = try await client.getGlucoseReadings()

        // Two graph readings plus the latest, sorted oldest first.
        XCTAssertEqual(readings.map(\.value), [135, 130, 125])
        XCTAssertEqual(readings.last?.trend, .flat)

        // The auto-selected patient is reported for persistence.
        XCTAssertEqual(sessions.values.last?.patientID, "patient-1")

        XCTAssertEqual(
            transport.requests.map(\.url?.absoluteString),
            [
                "https://api.libreview.io/llu/connections",
                "https://api.libreview.io/llu/connections/patient-1/graph",
            ]
        )

        // Authenticated requests carry the token and hashed account ID.
        let connections = transport.requests[0]
        XCTAssertEqual(connections.value(forHTTPHeaderField: "Authorization"), "Bearer existing.token")
        XCTAssertEqual(
            connections.value(forHTTPHeaderField: "Account-Id"),
            // SHA-256("user-1")
            "c6c289e49e9c05b2145860387b73bcb18df43fb09a1e4a4a9713c76c88bb541b"
        )
    }

    func test_invalidTokenRetriesWithFreshSession() async throws {
        let transport = StubTransport()

        transport.enqueue(statusCode: 401, json: #"{"message": "invalid or expired jwt"}"#)
        transport.enqueue(json: loginSuccess())
        transport.enqueue(json: graphSuccess)

        let client = LibreClient(
            email: "a@b.com",
            password: "pass",
            existingSession: session,
            transport: transport
        )

        let readings = try await client.getGlucoseReadings()

        XCTAssertEqual(readings.count, 3)
        XCTAssertEqual(
            transport.requests.map(\.url?.path),
            [
                "/llu/connections/patient-1/graph",
                "/llu/auth/login",
                "/llu/connections/patient-1/graph",
            ]
        )
    }

    func test_rateLimitDoesNotReauthenticate() async throws {
        let transport = StubTransport()
        transport.enqueue(statusCode: 430, json: #"{"message": "too many requests"}"#)

        let client = LibreClient(
            email: "a@b.com",
            password: "pass",
            existingSession: session,
            transport: transport
        )

        do {
            _ = try await client.getGlucoseReadings()
            XCTFail("Expected an error")
        } catch let error as LibreError {
            XCTAssertEqual(error.httpResponse?.statusCode, 430)
            XCTAssertFalse(error.isAuthenticationFailure)
        }

        XCTAssertEqual(transport.requests.count, 1)
    }

    func test_emptyConnectionsBody() async throws {
        let transport = StubTransport()
        transport.enqueue(json: "")

        let client = LibreClient(
            email: "a@b.com",
            password: "pass",
            existingSession: session,
            transport: transport
        )

        let connections = try await client.getConnections()
        XCTAssertEqual(connections, [])
    }

    func test_invalidCredentials() async throws {
        let transport = StubTransport()
        transport.enqueue(json: #"{"status": 2, "error": {"message": "notAuthenticated"}}"#)

        let client = LibreClient(email: "a@b.com", password: "wrong", transport: transport)

        do {
            _ = try await client.createSession()
            XCTFail("Expected an error")
        } catch let error as LibreError {
            XCTAssertEqual(error.status, 2)
            XCTAssertEqual(error.message, "notAuthenticated")
        }
    }
}
