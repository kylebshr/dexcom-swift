//
//  Responses.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import CGMKit
import Foundation

/// Every LibreLinkUp response wraps its payload in a status envelope.
struct LibreResponse<Value: Decodable & Sendable>: Decodable, Sendable {
    var status: Int
    var data: Value?
    var error: _ErrorMessage?

    /// Set by the client after decoding; not part of the response body.
    var httpResponse: HTTPResponseMetadata?

    enum CodingKeys: String, CodingKey {
        case status
        case data
        case error
    }

    func requireData() throws -> Value {
        guard let data else {
            throw LibreError(status: status, message: error?.message, httpResponse: httpResponse)
        }

        return data
    }
}

struct _ErrorMessage: Decodable, Sendable {
    var message: String?
}

struct _LoginData: Decodable, Sendable {
    var redirect: Bool?
    var region: String?
    var authTicket: _AuthTicket?
    var user: _User?
    var step: _Step?
}

struct _AuthTicket: Decodable, Sendable {
    var token: String
    var expires: TimeInterval
}

struct _User: Decodable, Sendable {
    var id: String
}

struct _Step: Decodable, Sendable {
    var type: String
}

struct _Connection: Decodable, Sendable {
    var patientId: String
    var firstName: String?
    var lastName: String?
    var targetLow: Int?
    var targetHigh: Int?
    var sensor: _Sensor?
    var glucoseMeasurement: _GlucoseItem?

    var connection: LibreConnection {
        LibreConnection(
            patientID: patientId,
            firstName: firstName,
            lastName: lastName,
            targetLowerBound: targetLow,
            targetUpperBound: targetHigh,
            sensor: sensor.map {
                LibreSensor(
                    serialNumber: $0.sn,
                    activationDate: $0.a.map(Date.init(timeIntervalSince1970:))
                )
            },
            latestReading: glucoseMeasurement?.reading
        )
    }
}

struct _Sensor: Decodable, Sendable {
    var sn: String?
    var a: TimeInterval?
}

struct _GraphData: Decodable, Sendable {
    var connection: _Connection?
    var graphData: [_GlucoseItem]?
}

/// The LibreLinkUp wire representation of a glucose measurement, shared by
/// the latest-reading, graph, and logbook payloads.
struct _GlucoseItem: Decodable, Sendable {
    var valueInMgPerDl: Double
    var trendArrow: Int?
    var date: Date
    var isHigh: Bool
    var isLow: Bool

    enum CodingKeys: String, CodingKey {
        case valueInMgPerDl = "ValueInMgPerDl"
        case trendArrow = "TrendArrow"
        case date = "FactoryTimestamp"
        case isHigh
        case isLow
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.valueInMgPerDl = try container.decode(Double.self, forKey: .valueInMgPerDl)
        self.trendArrow = try container.decodeIfPresent(Int.self, forKey: .trendArrow)
        self.isHigh = try container.decodeIfPresent(Bool.self, forKey: .isHigh) ?? false
        self.isLow = try container.decodeIfPresent(Bool.self, forKey: .isLow) ?? false

        // `FactoryTimestamp` is UTC; `Timestamp` is in the patient's local
        // time zone, which isn't included, so it can't be parsed reliably.
        let dateString = try container.decode(String.self, forKey: .date)

        guard let date = timestampFormatter.date(from: dateString) else {
            throw DecodingError.dataCorruptedError(
                forKey: .date,
                in: container,
                debugDescription: "Unexpected timestamp format: \(dateString)"
            )
        }

        self.date = date
    }

    var reading: GlucoseReading {
        // Out-of-range readings are flagged rather than reported with
        // sentinel values like the Share API, so clamp flagged values to the
        // shared sentinels for consistent formatting.
        var value = Int(valueInMgPerDl.rounded())

        if isLow {
            value = Swift.min(value, .lowestGlucoseValue)
        }

        if isHigh {
            value = Swift.max(value, .highestGlucoseValue)
        }

        return GlucoseReading(
            value: value,
            trend: TrendDirection(libreTrendArrow: trendArrow),
            date: date
        )
    }
}

// DateFormatter is documented to be thread-safe, so a shared instance is safe
// to use from concurrent decodes.
private nonisolated(unsafe) let timestampFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "GMT")
    formatter.dateFormat = "M/d/yyyy h:mm:ss a"
    return formatter
}()
