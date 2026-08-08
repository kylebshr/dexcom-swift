//
//  GlucoseReading.swift
//  CGMKit
//
//  Created by Kyle Bashour on 4/1/24.
//

import Foundation

/// A single CGM reading, independent of the vendor that produced it.
public struct GlucoseReading: Codable, Hashable, Sendable {
    /// The glucose value in mg/dL. Values at or below ``lowestGlucoseValue``
    /// or at or above ``highestGlucoseValue`` are sentinels for readings
    /// outside the sensor's measurable range.
    public var value: Int
    public var trend: TrendDirection
    public var date: Date

    public init(value: Int, trend: TrendDirection, date: Date) {
        self.value = value
        self.trend = trend
        self.date = date
    }
}

extension Int {
    /// Sentinel value for a reading below the sensor's measurable range
    /// (40–400 mg/dL). Displayed as "Low".
    package static let lowestGlucoseValue = 39

    /// Sentinel value for a reading above the sensor's measurable range
    /// (40–400 mg/dL). Displayed as "Hi".
    package static let highestGlucoseValue = 401
}

extension Double {
    package static let mmolConversionFactor: Double = 0.0555
}
