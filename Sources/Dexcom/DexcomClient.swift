//
//  DexcomClient.swift
//  Dexcom
//
//  Created by Kyle Bashour on 4/1/24.
//

import Foundation
import CGMKit

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum DexcomClientError: Error, Sendable {
    case failedToBuildURL
    case noSession
    case noUsernameOrPassword
}

/// A Dexcom Share session, returned by ``DexcomClient/createSession()``.
///
/// Persist this (it's `Codable`) and pass it back to
/// ``DexcomClient/init(username:password:existingSession:accountLocation:transport:onSessionChange:)``
/// to avoid authenticating on every launch.
public struct DexcomSession: Codable, Hashable, Sendable {
    public var accountID: UUID
    public var sessionID: UUID

    public init(accountID: UUID, sessionID: UUID) {
        self.accountID = accountID
        self.sessionID = sessionID
    }
}

/// A client for the Dexcom Share API.
///
/// Requires a Dexcom account with the Share feature enabled and at least one
/// follower.
public actor DexcomClient: GlucoseClient {
    private let username: String?
    private let password: String?
    private let location: AccountLocation
    private let transport: any HTTPTransport
    private let onSessionChange: (@Sendable (DexcomSession) -> Void)?

    private var session: DexcomSession?

    public init(
        username: String?,
        password: String?,
        existingSession: DexcomSession? = nil,
        accountLocation: AccountLocation,
        transport: any HTTPTransport = URLSessionTransport(),
        onSessionChange: (@Sendable (DexcomSession) -> Void)? = nil
    ) {
        self.username = username
        self.password = password
        self.session = existingSession
        self.location = accountLocation
        self.transport = transport
        self.onSessionChange = onSessionChange
    }

    public func getGlucoseReadings() async throws -> [GlucoseReading] {
        try await getGlucoseReadings(duration: .maxGlucoseDuration, maxCount: .maxGlucoseCount)
    }

    /// Readings for the given duration, sorted by date with the oldest
    /// first. New readings arrive roughly every 5 minutes.
    public func getGlucoseReadings(
        duration: Measurement<UnitDuration> = .maxGlucoseDuration,
        maxCount: Int = .maxGlucoseCount
    ) async throws -> [GlucoseReading] {
        try await withSession {
            try await self.readings(duration: duration, maxCount: maxCount)
        }
    }

    public func getLatestGlucoseReading() async throws -> GlucoseReading? {
        try await getGlucoseReadings(maxCount: 1).last
    }

    public func getCurrentGlucoseReading() async throws -> GlucoseReading? {
        try await getGlucoseReadings(duration: .init(value: 10, unit: .minutes), maxCount: 1).last
    }

    @discardableResult
    public func createSession() async throws -> DexcomSession {
        let accountID = try await getAccountID()
        let sessionID = try await getSessionID(accountID: accountID)
        let session = DexcomSession(accountID: accountID, sessionID: sessionID)

        self.session = session
        onSessionChange?(session)

        return session
    }

    /// Runs `operation` with a valid session, creating one first if needed,
    /// or retrying once with a fresh session if the API rejects the current
    /// one. Other failures — network errors, rate limits — propagate without
    /// touching the session, since re-authenticating can't fix them and adds
    /// load to endpoints that Dexcom rate limits aggressively.
    private func withSession<Value: Sendable>(
        _ operation: () async throws -> Value
    ) async throws -> Value {
        if session != nil {
            do {
                return try await operation()
            } catch let error as DexcomError where error.indicatesInvalidSession {
                // Fall through and retry with a fresh session.
            }
        }

        try await createSession()
        return try await operation()
    }

    private func readings(
        duration: Measurement<UnitDuration>,
        maxCount: Int
    ) async throws -> [GlucoseReading] {
        guard let session else {
            throw DexcomClientError.noSession
        }

        let readings: [_GlucoseReading] = try await post(
            endpoint: .readingsEndpoint,
            params: [
                "sessionId": session.sessionID.uuidString,
                "minutes": String(Int(duration.converted(to: .minutes).value)),
                "maxCount": String(maxCount),
            ]
        )

        return readings
            .map { GlucoseReading(value: $0.value, trend: $0.trend, date: $0.date) }
            .sorted { $0.date < $1.date }
    }

    private func getAccountID() async throws -> UUID {
        guard let username, let password else {
            throw DexcomClientError.noUsernameOrPassword
        }

        return try await post(
            endpoint: .authenticateEndpoint,
            body: GetAccountIDParams(
                accountName: username,
                password: password,
                applicationId: location.appID
            )
        )
    }

    private func getSessionID(accountID: UUID) async throws -> UUID {
        guard let password else {
            throw DexcomClientError.noUsernameOrPassword
        }

        return try await post(
            endpoint: .loginEndpoint,
            body: GetSessionIDParams(
                accountId: accountID,
                password: password,
                applicationId: location.appID
            )
        )
    }

    private func post<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        endpoint: String,
        params: [String: String]? = nil,
        body: Body?
    ) async throws -> Response {
        let url = location.url.appendingPathComponent(endpoint)

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            throw DexcomClientError.failedToBuildURL
        }

        if let params {
            components.queryItems = params.map {
                URLQueryItem(name: $0.key, value: $0.value)
            }
        }

        guard let url = components.url else {
            throw DexcomClientError.failedToBuildURL
        }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Dexcom Share/3.0.2.11 CFNetwork/711.2.23 Darwin/14.0.0", forHTTPHeaderField: "User-Agent")
        request.httpMethod = "POST"

        if let body {
            request.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response) = try await transport.data(for: request)

        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch let decodingError {
            if var dexcomError = try? JSONDecoder().decode(DexcomError.self, from: data) {
                dexcomError.httpResponse = HTTPResponseMetadata(response: response)
                throw dexcomError
            }

            throw ResponseDecodingError(error: decodingError, body: data, response: response)
        }
    }

    private func post<Response: Decodable & Sendable>(endpoint: String, params: [String: String]? = nil) async throws -> Response {
        try await post(endpoint: endpoint, params: params, body: Optional<String>.none)
    }
}
