//
//  TrendDirection.swift
//  CGMKit
//
//  Created by Kyle Bashour on 4/1/24.
//

import Foundation

/// The direction a glucose value is trending.
///
/// The raw values match the strings used by the Dexcom Share API, and are
/// also used when encoding readings from other vendors.
public enum TrendDirection: String, Codable, CaseIterable, Sendable {
    case none = "None"
    case doubleUp = "DoubleUp"
    case singleUp = "SingleUp"
    case fortyFiveUp = "FortyFiveUp"
    case flat = "Flat"
    case fortyFiveDown = "FortyFiveDown"
    case singleDown = "SingleDown"
    case doubleDown = "DoubleDown"
    case notComputable = "NotComputable"
    case rateOutOfRange = "RateOutOfRange"
}
