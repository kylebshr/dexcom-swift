import XCTest
@testable import Libre
@testable import CGMKit

final class ResponsesTests: XCTestCase {
    func test_glucoseItemDecoding() throws {
        let json = Data("""
        {
            "FactoryTimestamp": "6/20/2023 4:44:13 AM",
            "Timestamp": "6/20/2023 6:44:13 AM",
            "type": 1,
            "ValueInMgPerDl": 125,
            "TrendArrow": 3,
            "TrendMessage": null,
            "MeasurementColor": 1,
            "GlucoseUnits": 0,
            "Value": 6.9,
            "isHigh": false,
            "isLow": false
        }
        """.utf8)

        let item = try JSONDecoder().decode(_GlucoseItem.self, from: json)
        let reading = item.reading

        XCTAssertEqual(reading.value, 125)
        XCTAssertEqual(reading.trend, .flat)
        // FactoryTimestamp is UTC: 2023-06-20T04:44:13Z.
        XCTAssertEqual(reading.date, Date(timeIntervalSince1970: 1687236253))
    }

    func test_glucoseItemDecodingWithoutTrendArrow() throws {
        // Graph readings don't include a trend arrow.
        let json = Data("""
        {
            "FactoryTimestamp": "6/19/2023 4:48:28 PM",
            "Timestamp": "6/19/2023 6:48:28 PM",
            "type": 0,
            "ValueInMgPerDl": 174,
            "MeasurementColor": 1,
            "GlucoseUnits": 0,
            "Value": 9.7,
            "isHigh": false,
            "isLow": false
        }
        """.utf8)

        let item = try JSONDecoder().decode(_GlucoseItem.self, from: json)
        XCTAssertEqual(item.reading.trend, TrendDirection.none)
        XCTAssertEqual(item.reading.value, 174)
    }

    func test_glucoseItemRoundsFractionalValues() throws {
        let json = Data("""
        {"FactoryTimestamp": "6/20/2023 4:44:13 AM", "ValueInMgPerDl": 124.5, "isHigh": false, "isLow": false}
        """.utf8)

        let item = try JSONDecoder().decode(_GlucoseItem.self, from: json)
        XCTAssertEqual(item.reading.value, 125)
    }

    func test_outOfRangeReadingsClampToSentinels() throws {
        let low = Data("""
        {"FactoryTimestamp": "6/20/2023 4:44:13 AM", "ValueInMgPerDl": 40, "isHigh": false, "isLow": true}
        """.utf8)

        let high = Data("""
        {"FactoryTimestamp": "6/20/2023 4:44:13 AM", "ValueInMgPerDl": 400, "isHigh": true, "isLow": false}
        """.utf8)

        XCTAssertEqual(try JSONDecoder().decode(_GlucoseItem.self, from: low).reading.value, 39)
        XCTAssertEqual(try JSONDecoder().decode(_GlucoseItem.self, from: high).reading.value, 401)
    }

    func test_invalidTimestampThrows() {
        let json = Data("""
        {"FactoryTimestamp": "not a date", "ValueInMgPerDl": 100, "isHigh": false, "isLow": false}
        """.utf8)

        XCTAssertThrowsError(try JSONDecoder().decode(_GlucoseItem.self, from: json))
    }

    func test_loginResponseDecoding() throws {
        let json = Data("""
        {
            "status": 0,
            "data": {
                "user": {"id": "12345-abcde", "firstName": "Kyle", "country": "US"},
                "authTicket": {"token": "a.b.c", "expires": 1687236253, "duration": 15552000000}
            }
        }
        """.utf8)

        let response = try JSONDecoder().decode(LibreResponse<_LoginData>.self, from: json)
        XCTAssertEqual(response.status, 0)
        XCTAssertEqual(response.data?.authTicket?.token, "a.b.c")
        XCTAssertEqual(response.data?.authTicket?.expires, 1687236253)
        XCTAssertEqual(response.data?.user?.id, "12345-abcde")
        XCTAssertNil(response.data?.redirect)
        XCTAssertNil(response.data?.step)
    }

    func test_loginRedirectDecoding() throws {
        let json = Data(#"{"status": 0, "data": {"redirect": true, "region": "de"}}"#.utf8)

        let response = try JSONDecoder().decode(LibreResponse<_LoginData>.self, from: json)
        XCTAssertEqual(response.data?.redirect, true)
        XCTAssertEqual(response.data?.region, "de")
    }

    func test_loginTermsStepDecoding() throws {
        let json = Data("""
        {
            "status": 4,
            "data": {
                "step": {"type": "tou", "componentName": "AcceptDocument", "props": {"reaccept": true}},
                "user": {"id": "12345-abcde", "country": "NL"},
                "authTicket": {"token": "partial.token", "expires": 1686818182, "duration": 3600000}
            }
        }
        """.utf8)

        let response = try JSONDecoder().decode(LibreResponse<_LoginData>.self, from: json)
        XCTAssertEqual(response.status, 4)
        XCTAssertEqual(response.data?.step?.type, "tou")
        XCTAssertEqual(response.data?.authTicket?.token, "partial.token")
    }

    func test_errorEnvelopeDecoding() throws {
        let json = Data(#"{"status": 2, "error": {"message": "notAuthenticated"}}"#.utf8)

        let response = try JSONDecoder().decode(LibreResponse<_LoginData>.self, from: json)
        XCTAssertEqual(response.status, 2)
        XCTAssertNil(response.data)
        XCTAssertEqual(response.error?.message, "notAuthenticated")

        XCTAssertThrowsError(try response.requireData()) { error in
            guard let error = error as? LibreError else {
                return XCTFail("Expected LibreError, got \(error)")
            }

            XCTAssertEqual(error.status, 2)
            XCTAssertEqual(error.message, "notAuthenticated")
            XCTAssertTrue(error.isAuthenticationFailure)
        }
    }

    func test_connectionDecoding() throws {
        let json = Data("""
        {
            "id": "7f6479d7-8345-11eb-8e82-0242ac110006",
            "patientId": "6637a91e-826d-11eb-9b45-0242ac110002",
            "country": "NL",
            "status": 2,
            "firstName": "Levi",
            "lastName": "Zandbergen",
            "targetLow": 70,
            "targetHigh": 180,
            "uom": 0,
            "sensor": {"deviceId": "", "sn": "0E8ARW1KE0", "a": 1686161859, "w": 60, "pt": 4},
            "glucoseMeasurement": {
                "FactoryTimestamp": "6/20/2023 4:44:13 AM",
                "type": 1,
                "ValueInMgPerDl": 125,
                "TrendArrow": 4,
                "GlucoseUnits": 0,
                "Value": 6.9,
                "isHigh": false,
                "isLow": false
            }
        }
        """.utf8)

        let connection = try JSONDecoder().decode(_Connection.self, from: json).connection

        XCTAssertEqual(connection.patientID, "6637a91e-826d-11eb-9b45-0242ac110002")
        XCTAssertEqual(connection.firstName, "Levi")
        XCTAssertEqual(connection.lastName, "Zandbergen")
        XCTAssertEqual(connection.targetLowerBound, 70)
        XCTAssertEqual(connection.targetUpperBound, 180)
        XCTAssertEqual(connection.sensor?.serialNumber, "0E8ARW1KE0")
        XCTAssertEqual(connection.sensor?.activationDate, Date(timeIntervalSince1970: 1686161859))
        XCTAssertEqual(connection.latestReading?.value, 125)
        XCTAssertEqual(connection.latestReading?.trend, .fortyFiveUp)
    }

    func test_graphDataDecoding() throws {
        let json = Data("""
        {
            "status": 0,
            "data": {
                "connection": {
                    "patientId": "6637a91e-826d-11eb-9b45-0242ac110002",
                    "glucoseMeasurement": {
                        "FactoryTimestamp": "6/20/2023 4:44:13 AM",
                        "ValueInMgPerDl": 125,
                        "TrendArrow": 3,
                        "isHigh": false,
                        "isLow": false
                    }
                },
                "activeSensors": [],
                "graphData": [
                    {"FactoryTimestamp": "6/19/2023 4:48:28 PM", "ValueInMgPerDl": 174, "isHigh": false, "isLow": false},
                    {"FactoryTimestamp": "6/19/2023 5:03:28 PM", "ValueInMgPerDl": 168, "isHigh": false, "isLow": false}
                ]
            }
        }
        """.utf8)

        let response = try JSONDecoder().decode(LibreResponse<_GraphData>.self, from: json)
        let graph = try response.requireData()

        XCTAssertEqual(graph.graphData?.count, 2)
        XCTAssertEqual(graph.graphData?.first?.reading.value, 174)
        XCTAssertEqual(graph.connection?.glucoseMeasurement?.reading.value, 125)
    }
}
