//
//  Constants.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import Foundation

extension URL {
    static let libreBaseURL = URL(string: "https://api.libreview.io")!
}

extension String {
    static let loginEndpoint = "llu/auth/login"
    static let connectionsEndpoint = "llu/connections"

    /// Followed by the step type, e.g. `auth/continue/tou`.
    static let continueEndpoint = "auth/continue"

    static let libreProduct = "llu.ios"
}

extension Int {
    /// The envelope status returned for invalid credentials or sessions.
    static let notAuthenticatedStatus = 2

    /// The envelope status returned when login requires completing a step,
    /// such as accepting updated terms of use.
    static let stepRequiredStatus = 4
}

extension TimeInterval {
    /// How recent a reading must be for ``LibreClient/getCurrentGlucoseReading()``.
    static let currentReadingMaxAge: TimeInterval = 10 * 60
}
