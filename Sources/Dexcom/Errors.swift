//
//  Errors.swift
//  Dexcom
//
//  Created by Kyle Bashour on 4/1/24.
//

import Foundation
import CGMKit

public enum ErrorCode: String, Codable, Sendable {
    case sessionIdNotFound = "SessionIdNotFound"
    case sessionNotValid = "SessionNotValid"
    case accountPasswordInvalid = "AccountPasswordInvalid"
    case authenticateMaxAttemptsExceeed = "SSO_AuthenticateMaxAttemptsExceeed"
    case invalidArgument = "InvalidArgument"
}

public struct DexcomError: Codable, Error, Sendable {
    public var code: ErrorCode?
    public var message: String?

    /// The HTTP response that carried this error, including the status code
    /// and headers such as `Retry-After`.
    public var httpResponse: HTTPResponseMetadata? = nil

    enum CodingKeys: String, CodingKey {
        case code = "Code"
        case message = "Message"
    }

    /// Whether this error indicates the session is no longer valid, as
    /// opposed to a transient failure like rate limiting.
    public var indicatesInvalidSession: Bool {
        code == .sessionIdNotFound || code == .sessionNotValid
    }
}
