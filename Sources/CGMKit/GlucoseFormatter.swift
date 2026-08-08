//
//  GlucoseFormatter.swift
//  CGMKit
//
//  Created by Kyle Bashour on 5/7/24.
//

import Foundation

public struct GlucoseFormatter: FormatStyle, Sendable {
    public enum Unit: Codable, Sendable {
        case mgdl
        case mmolL
    }

    public let unit: Unit

    /// Whether out-of-range sentinel values are formatted as "Low"/"Hi"
    /// instead of numbers. Defaults to `true`.
    public let usesOutOfRangeText: Bool

    public init(unit: Unit, usesOutOfRangeText: Bool = true) {
        self.unit = unit
        self.usesOutOfRangeText = usesOutOfRangeText
    }

    public func format(_ value: Int) -> String {
        // Readings outside the sensor's measurable range (40–400 mg/dL) are
        // represented with sentinel values: 39 means below range and 401 means
        // above range. These aren't real numbers, so display them as
        // "Low"/"Hi" regardless of unit. The casing assumes the caller applies
        // small caps (e.g. SwiftUI's `.lowercaseSmallCaps()`) at display time.
        if usesOutOfRangeText {
            if value <= .lowestGlucoseValue {
                return "Low"
            }

            if value >= .highestGlucoseValue {
                return "Hi"
            }
        }

        switch unit {
        case .mgdl:
            return value.formatted(.number.precision(.fractionLength(0)))
        case .mmolL:
            return (Double(value) * .mmolConversionFactor).formatted(.number.precision(.fractionLength(1)))
        }
    }
}

public extension FormatStyle where Self == GlucoseFormatter {
    static func glucose(_ unit: GlucoseFormatter.Unit, usesOutOfRangeText: Bool = true) -> Self {
        GlucoseFormatter(unit: unit, usesOutOfRangeText: usesOutOfRangeText)
    }
}
