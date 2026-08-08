//
//  LibreClient.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import CGMKit
import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A client for the LibreLinkUp API, which serves readings for FreeStyle
/// Libre sensors shared with a LibreLinkUp follower account.
///
/// Readings come from LibreLinkUp's sharing feature: the account logs in with
/// its LibreLinkUp credentials and reads glucose data for a patient it
/// follows. If ``LibreSession/patientID`` isn't set, the account's first
/// connection is used and reported through `onSessionChange`.
public actor LibreClient: GlucoseClient {
    /// The LibreLinkUp app version sent with every request. The API rejects
    /// versions it considers outdated, so this may need to be overridden
    /// before a library update ships a newer default.
    public static let defaultVersion = "4.12.0"

    private let email: String?
    private let password: String?
    private let version: String
    private let transport: any HTTPTransport
    private let onSessionChange: (@Sendable (LibreSession) -> Void)?

    private var region: LibreRegion?
    private var session: LibreSession?
    private var patientID: String?

    public init(
        email: String?,
        password: String?,
        existingSession: LibreSession? = nil,
        region: LibreRegion? = nil,
        version: String = LibreClient.defaultVersion,
        transport: any HTTPTransport = URLSessionTransport(),
        onSessionChange: (@Sendable (LibreSession) -> Void)? = nil
    ) {
        self.email = email
        self.password = password
        self.session = existingSession
        self.patientID = existingSession?.patientID
        self.region = existingSession?.region ?? region
        self.version = version
        self.transport = transport
        self.onSessionChange = onSessionChange
    }

    /// Selects the patient to fetch readings for — one of the account's
    /// connections from ``getConnections()``. Pass nil to go back to
    /// selecting the account's first connection automatically.
    public func setPatientID(_ patientID: String?) {
        self.patientID = patientID

        if var session {
            session.patientID = patientID
            self.session = session
            onSessionChange?(session)
        }
    }

    /// All available readings for the patient: roughly the last 12 hours at
    /// 15-minute granularity, plus the latest reading. Sorted by date with
    /// the oldest first. New readings arrive roughly every minute.
    public func getGlucoseReadings() async throws -> [GlucoseReading] {
        let graph = try await getGraph()
        var readings = (graph.graphData ?? []).map(\.reading)

        if let latest = graph.connection?.glucoseMeasurement?.reading {
            readings.removeAll { $0.date == latest.date }
            readings.append(latest)
        }

        return readings.sorted { $0.date < $1.date }
    }

    public func getLatestGlucoseReading() async throws -> GlucoseReading? {
        try await getGraph().connection?.glucoseMeasurement?.reading
    }

    public func getCurrentGlucoseReading() async throws -> GlucoseReading? {
        guard let reading = try await getLatestGlucoseReading(),
              Date().timeIntervalSince(reading.date) <= .currentReadingMaxAge
        else {
            return nil
        }

        return reading
    }

    /// The patients this account follows.
    public func getConnections() async throws -> [LibreConnection] {
        try await withSession { session in
            let response: LibreResponse<[_Connection]> = try await self.get(
                endpoint: .connectionsEndpoint,
                session: session
            )

            // The API returns an empty body rather than an empty array when
            // the account has no connections.
            return (response.data ?? []).map(\.connection)
        }
    }

    /// The patient's logbook: glucose events such as alarms and manual
    /// scans. Sorted by date with the oldest first.
    public func getLogbook() async throws -> [GlucoseReading] {
        let patientID = try await resolvePatientID()

        return try await withSession { session in
            let response: LibreResponse<[_GlucoseItem]> = try await self.get(
                endpoint: "\(String.connectionsEndpoint)/\(patientID)/logbook",
                session: session
            )

            return try response.requireData()
        }
        .map(\.reading)
        .sorted { $0.date < $1.date }
    }

    /// Logs in with the client's email and password, following regional
    /// redirects and accepting any pending terms-of-use or privacy-policy
    /// updates automatically.
    @discardableResult
    public func createSession() async throws -> LibreSession {
        guard let email, let password else {
            throw LibreClientError.noEmailOrPassword
        }

        func logIn() async throws -> LibreResponse<_LoginData> {
            try await post(
                endpoint: .loginEndpoint,
                body: LoginParams(email: email, password: password)
            )
        }

        var response = try await logIn()

        // A valid login against the wrong regional host returns the region
        // to retry against instead of a session.
        var redirects = 0
        while response.data?.redirect == true, let regionValue = response.data?.region {
            redirects += 1

            guard redirects <= 2 else {
                throw LibreClientError.tooManyRedirects
            }

            region = LibreRegion(rawValue: regionValue)
            response = try await logIn()
        }

        // Updated terms of use or privacy policy must be accepted before the
        // session is usable. The login response includes a token that
        // authorizes the acceptance, which returns a normal login response.
        var steps = 0
        while let step = response.data?.step {
            steps += 1

            guard steps <= 3, let token = response.data?.authTicket?.token else {
                throw LibreClientError.unsupportedLoginStep(step.type)
            }

            response = try await post(
                endpoint: "\(String.continueEndpoint)/\(step.type)",
                token: token
            )
        }

        guard let ticket = response.data?.authTicket, let user = response.data?.user else {
            throw LibreError(
                status: response.status,
                message: response.error?.message,
                httpResponse: response.httpResponse
            )
        }

        let session = LibreSession(
            token: ticket.token,
            expirationDate: Date(timeIntervalSince1970: ticket.expires),
            userID: user.id,
            region: region,
            patientID: patientID
        )

        self.session = session
        onSessionChange?(session)

        return session
    }

    private func getGraph() async throws -> _GraphData {
        let patientID = try await resolvePatientID()

        return try await withSession { session in
            let response: LibreResponse<_GraphData> = try await self.get(
                endpoint: "\(String.connectionsEndpoint)/\(patientID)/graph",
                session: session
            )

            return try response.requireData()
        }
    }

    private func resolvePatientID() async throws -> String {
        if let patientID {
            return patientID
        }

        guard let connection = try await getConnections().first else {
            throw LibreClientError.noConnections
        }

        setPatientID(connection.patientID)

        return connection.patientID
    }

    /// Runs `operation` with a valid session, creating one first if there's
    /// no unexpired session, or retrying once with a fresh session if the
    /// API rejects the current one. Other failures — network errors, rate
    /// limits — propagate without touching the session.
    private func withSession<Value: Sendable>(
        _ operation: (LibreSession) async throws -> Value
    ) async throws -> Value {
        if let session, !session.isExpired {
            do {
                return try await operation(session)
            } catch let error as LibreError where error.isAuthenticationFailure {
                // Fall through and retry with a fresh session.
            }
        }

        return try await operation(createSession())
    }

    private func get<Response: Decodable & Sendable>(
        endpoint: String,
        session: LibreSession
    ) async throws -> LibreResponse<Response> {
        try await send(
            method: "GET",
            endpoint: endpoint,
            body: Optional<String>.none,
            token: session.token,
            accountIDHash: session.hashedUserID
        )
    }

    private func post<Response: Decodable & Sendable>(
        endpoint: String,
        body: (some Encodable & Sendable)? = Optional<String>.none,
        token: String? = nil
    ) async throws -> LibreResponse<Response> {
        try await send(
            method: "POST",
            endpoint: endpoint,
            body: body,
            token: token,
            accountIDHash: nil
        )
    }

    private func send<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        method: String,
        endpoint: String,
        body: Body?,
        token: String?,
        accountIDHash: String?
    ) async throws -> LibreResponse<Response> {
        let baseURL = region?.url ?? .libreBaseURL
        let url = baseURL.appendingPathComponent(endpoint)

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(.libreProduct, forHTTPHeaderField: "product")
        request.setValue(version, forHTTPHeaderField: "version")

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        if let accountIDHash {
            request.setValue(accountIDHash, forHTTPHeaderField: "Account-Id")
        }

        if let body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, urlResponse) = try await transport.data(for: request)
        let httpResponse = HTTPResponseMetadata(response: urlResponse)

        // An empty 2xx body means an empty result — notably, no connections.
        if data.isEmpty, let httpResponse, (200..<300).contains(httpResponse.statusCode) {
            return LibreResponse(status: 0, data: nil, error: nil, httpResponse: httpResponse)
        }

        do {
            var response = try JSONDecoder().decode(LibreResponse<Response>.self, from: data)
            response.httpResponse = httpResponse

            guard response.data != nil || response.status == 0 || response.status == .stepRequiredStatus else {
                throw LibreError(
                    status: response.status,
                    message: response.error?.message,
                    httpResponse: httpResponse
                )
            }

            return response
        } catch let error as LibreError {
            throw error
        } catch let decodingError {
            // Some failures skip the envelope, e.g. `{"message": "..."}`
            // with a 401 status for an invalid token.
            if let error = try? JSONDecoder().decode(_ErrorMessage.self, from: data),
               let message = error.message {
                throw LibreError(status: nil, message: message, httpResponse: httpResponse)
            }

            throw ResponseDecodingError(error: decodingError, body: data, response: urlResponse)
        }
    }
}
