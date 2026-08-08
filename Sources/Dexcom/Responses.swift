//
//  Responses.swift
//  Dexcom
//
//  Created by Kyle Bashour on 4/1/24.
//

import Foundation
import CGMKit

/// The Share API's wire representation of a glucose reading.
struct _GlucoseReading: Codable, Sendable {
    var value: Int
    var trend: TrendDirection
    var date: Date

    enum CodingKeys: String, CodingKey {
        case value = "Value"
        case trend = "Trend"
        case date = "WT"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.value = try container.decode(Int.self, forKey: .value)
        self.trend = try container.decode(TrendDirection.self, forKey: .trend)

        let dateString = try container.decode(String.self, forKey: .date)
            .trimmingCharacters(in: .decimalDigits.inverted)
        self.date = Date(timeIntervalSince1970: (Double(dateString) ?? 0) / 1000.0)
    }
}
