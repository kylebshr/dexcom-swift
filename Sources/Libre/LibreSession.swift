//
//  LibreSession.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import Crypto
import Foundation

/// A LibreLinkUp session, returned by ``LibreClient/createSession()``.
///
/// Persist this (it's `Codable`) and pass it back to
/// ``LibreClient/init(email:password:existingSession:region:version:transport:onSessionChange:)``
/// to avoid logging in again. Tokens are long-lived — typically months.
public struct LibreSession: Codable, Hashable, Sendable {
    /// The bearer token used to authorize requests.
    public var token: String

    /// When ``token`` expires.
    public var expirationDate: Date

    /// The LibreLinkUp account's user ID.
    public var userID: String

    /// The regional host this session was created against, if the account
    /// lives in a specific region.
    public var region: LibreRegion?

    /// The patient readings are fetched for. Populated automatically with
    /// the account's first connection if not set explicitly.
    public var patientID: String?

    public init(
        token: String,
        expirationDate: Date,
        userID: String,
        region: LibreRegion? = nil,
        patientID: String? = nil
    ) {
        self.token = token
        self.expirationDate = expirationDate
        self.userID = userID
        self.region = region
        self.patientID = patientID
    }

    public var isExpired: Bool {
        expirationDate <= Date()
    }

    /// The SHA-256 hex digest of ``userID``, sent as the `Account-Id` header.
    var hashedUserID: String {
        SHA256.hash(data: Data(userID.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
