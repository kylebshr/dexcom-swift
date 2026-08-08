import XCTest
import Libre
import CGMKit

final class TrendDirectionLibreTests: XCTestCase {
    func test_arrowMapping() {
        XCTAssertEqual(TrendDirection(libreTrendArrow: 1), .singleDown)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 2), .fortyFiveDown)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 3), .flat)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 4), .fortyFiveUp)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 5), .singleUp)
    }

    func test_unknownArrowsMapToNone() {
        XCTAssertEqual(TrendDirection(libreTrendArrow: nil), TrendDirection.none)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 0), TrendDirection.none)
        XCTAssertEqual(TrendDirection(libreTrendArrow: 6), TrendDirection.none)
    }
}
