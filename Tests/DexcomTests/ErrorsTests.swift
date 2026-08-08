import XCTest
@testable import Dexcom
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class ErrorsTests: XCTestCase {
    func test_dexcomErrorDecodingIgnoresHTTPResponse() throws {
        let json = Data(#"{"Code": "SessionNotValid", "Message": "Session ID is invalid"}"#.utf8)
        var error = try JSONDecoder().decode(DexcomError.self, from: json)

        XCTAssertEqual(error.code, .sessionNotValid)
        XCTAssertEqual(error.message, "Session ID is invalid")
        XCTAssertNil(error.httpResponse)

        error.httpResponse = HTTPResponseMetadata(statusCode: 401)
        XCTAssertEqual(error.httpResponse?.statusCode, 401)
    }
}
