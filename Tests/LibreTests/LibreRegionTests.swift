import XCTest
@testable import Libre

final class LibreRegionTests: XCTestCase {
    func test_regionalURLs() {
        XCTAssertEqual(LibreRegion.unitedStates.url.absoluteString, "https://api-us.libreview.io")
        XCTAssertEqual(LibreRegion.germany.url.absoluteString, "https://api-de.libreview.io")
        XCTAssertEqual(LibreRegion(rawValue: "eu2").url.absoluteString, "https://api-eu2.libreview.io")
    }

    func test_serverProvidedRegionsRoundTrip() throws {
        // Regions decode from whatever string the server returns, including
        // ones this library doesn't know about yet.
        let region = try JSONDecoder().decode(LibreRegion.self, from: Data(#""br""#.utf8))
        XCTAssertEqual(region.rawValue, "br")
        XCTAssertEqual(region.url.absoluteString, "https://api-br.libreview.io")
    }
}
