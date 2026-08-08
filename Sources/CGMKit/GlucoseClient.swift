//
//  GlucoseClient.swift
//  CGMKit
//
//  Created by Kyle Bashour on 8/8/26.
//

import Foundation

/// A vendor-neutral interface for fetching glucose readings, implemented by
/// each vendor's client. Useful for writing UI and caching layers that don't
/// care where readings come from, and for mocking in tests.
public protocol GlucoseClient: Sendable {
    /// All available readings, sorted by date with the oldest first.
    func getGlucoseReadings() async throws -> [GlucoseReading]

    /// The most recent reading, however old it may be.
    func getLatestGlucoseReading() async throws -> GlucoseReading?

    /// The most recent reading, or nil if it isn't current (within the last
    /// 10 minutes).
    func getCurrentGlucoseReading() async throws -> GlucoseReading?
}
