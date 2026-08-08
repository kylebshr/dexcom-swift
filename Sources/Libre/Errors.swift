//
//  Errors.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import CGMKit
import Foundation

public enum LibreClientError: Error, Sendable {
    case failedToBuildURL
    case noEmailOrPassword

    /// Logging in kept redirecting between regional hosts.
    case tooManyRedirects

    /// Logging in requires completing steps (beyond accepting the terms of
    /// use or privacy policy, which are accepted automatically) that can only
    /// be done in the LibreLinkUp app. The associated value is the step type
    /// reported by the API.
    case unsupportedLoginStep(String)

    /// The account doesn't follow any patients. Readings come from the
    /// LibreLinkUp sharing feature, so the account needs at least one
    /// accepted connection.
    case noConnections
}

/// An error returned by the LibreLinkUp API.
public struct LibreError: Error, Sendable {
    /// The status value from the response envelope, if one was present.
    public var status: Int?
    public var message: String?

    /// The HTTP response that carried this error, including the status code
    /// and headers such as `Retry-After`.
    public var httpResponse: HTTPResponseMetadata?

    public init(status: Int? = nil, message: String? = nil, httpResponse: HTTPResponseMetadata? = nil) {
        self.status = status
        self.message = message
        self.httpResponse = httpResponse
    }

    /// Whether this error indicates the session is no longer valid, as
    /// opposed to a transient failure like rate limiting.
    public var isAuthenticationFailure: Bool {
        httpResponse?.statusCode == 401 || status == .notAuthenticatedStatus
    }

    /// Whether this error indicates rate limiting. The API uses both the
    /// standard 429 and the nonstandard 430 status code for this.
    public var isRateLimited: Bool {
        httpResponse?.statusCode == 429 || httpResponse?.statusCode == 430
    }
}
