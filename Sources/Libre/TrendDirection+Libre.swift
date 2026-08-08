//
//  TrendDirection+Libre.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import CGMKit

extension TrendDirection {
    /// Creates a direction from LibreLinkUp's `TrendArrow` value.
    ///
    /// Libre reports five arrows, mapped here to the cases whose glyphs match
    /// what the Libre app displays: 1 (falling quickly, ↓) through 5 (rising
    /// quickly, ↑). Historical graph readings have no trend arrow, and map to
    /// ``TrendDirection/none``.
    public init(libreTrendArrow: Int?) {
        switch libreTrendArrow {
        case 1: self = .singleDown
        case 2: self = .fortyFiveDown
        case 3: self = .flat
        case 4: self = .fortyFiveUp
        case 5: self = .singleUp
        default: self = .none
        }
    }
}
