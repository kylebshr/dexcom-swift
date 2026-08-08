//
//  LibreRegion.swift
//  Libre
//
//  Created by Kyle Bashour on 8/8/26.
//

import Foundation

/// A regional LibreLinkUp API host.
///
/// Logging in against the global host with an account that lives in a
/// different region returns a redirect containing the correct region, which
/// ``LibreClient`` follows automatically — so this rarely needs to be
/// provided up front. It's modeled as a raw string so regions the server
/// starts returning in the future keep working without a library update.
public struct LibreRegion: RawRepresentable, Codable, Hashable, Sendable {
    public var rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let unitedStates = LibreRegion(rawValue: "us")
    public static let europe = LibreRegion(rawValue: "eu")
    public static let europe2 = LibreRegion(rawValue: "eu2")
    public static let germany = LibreRegion(rawValue: "de")
    public static let france = LibreRegion(rawValue: "fr")
    public static let japan = LibreRegion(rawValue: "jp")
    public static let asiaPacific = LibreRegion(rawValue: "ap")
    public static let australia = LibreRegion(rawValue: "au")
    public static let unitedArabEmirates = LibreRegion(rawValue: "ae")
    public static let canada = LibreRegion(rawValue: "ca")
    public static let latinAmerica = LibreRegion(rawValue: "la")
    public static let russia = LibreRegion(rawValue: "ru")

    var url: URL {
        URL(string: "https://api-\(rawValue).libreview.io") ?? .libreBaseURL
    }
}
