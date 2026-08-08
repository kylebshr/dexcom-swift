//
//  LibreConnection.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import CGMKit
import Foundation

/// A patient the LibreLinkUp account follows.
public struct LibreConnection: Codable, Hashable, Identifiable, Sendable {
    /// The patient ID, used to fetch readings for this connection.
    public var patientID: String
    public var firstName: String?
    public var lastName: String?

    /// The patient's target range in mg/dL, as configured in LibreLinkUp.
    public var targetLowerBound: Int?
    public var targetUpperBound: Int?

    public var sensor: LibreSensor?

    /// The most recent reading for this patient, if one was included.
    public var latestReading: GlucoseReading?

    public var id: String { patientID }

    public init(
        patientID: String,
        firstName: String? = nil,
        lastName: String? = nil,
        targetLowerBound: Int? = nil,
        targetUpperBound: Int? = nil,
        sensor: LibreSensor? = nil,
        latestReading: GlucoseReading? = nil
    ) {
        self.patientID = patientID
        self.firstName = firstName
        self.lastName = lastName
        self.targetLowerBound = targetLowerBound
        self.targetUpperBound = targetUpperBound
        self.sensor = sensor
        self.latestReading = latestReading
    }
}

/// The sensor currently associated with a connection.
public struct LibreSensor: Codable, Hashable, Sendable {
    public var serialNumber: String?
    public var activationDate: Date?

    public init(serialNumber: String? = nil, activationDate: Date? = nil) {
        self.serialNumber = serialNumber
        self.activationDate = activationDate
    }
}
