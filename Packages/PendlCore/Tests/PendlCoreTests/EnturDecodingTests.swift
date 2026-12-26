import XCTest
@testable import PendlCore

final class EnturDecodingTests: XCTestCase {
    func testDecodesQuayDeparturesWithRealtimeDelayAndCancellation() throws {
        let json = """
        {
          "data": {
            "quay": {
              "id": "NSR:Quay:1145",
              "estimatedCalls": [
                {
                  "realtime": true,
                  "aimedDepartureTime": "2026-12-26T18:14:00+01:00",
                  "expectedDepartureTime": "2026-12-26T18:17:00+01:00",
                  "cancellation": false,
                  "destinationDisplay": { "frontText": "Stavanger" },
                  "quay": { "id": "NSR:Quay:1145", "publicCode": "5" },
                  "serviceJourney": {
                    "line": {
                      "id": "GOA:Line:59",
                      "publicCode": "L5",
                      "name": "Jærbanen",
                      "transportMode": "rail",
                      "presentation": { "colour": "8DC63F", "textColour": "FFFFFF" }
                    }
                  }
                },
                {
                  "realtime": false,
                  "aimedDepartureTime": "2026-12-26T18:44:00+01:00",
                  "expectedDepartureTime": null,
                  "cancellation": true,
                  "destinationDisplay": { "frontText": "Stavanger" },
                  "quay": { "id": "NSR:Quay:1145", "publicCode": "5" },
                  "serviceJourney": {
                    "line": {
                      "id": "GOA:Line:59",
                      "publicCode": "L5",
                      "name": "Jærbanen",
                      "transportMode": "rail",
                      "presentation": null
                    }
                  }
                }
              ]
            }
          }
        }
        """.data(using: .utf8)!

        let departures = try EnturDecoder.decodeDepartures(data: json)
        XCTAssertEqual(departures.count, 2)

        let first = departures[0]
        XCTAssertEqual(first.lineId, "GOA:Line:59")
        XCTAssertEqual(first.linePublicCode, "L5")
        XCTAssertEqual(first.transportMode, .rail)
        XCTAssertEqual(first.quayPublicCode, "5")
        XCTAssertEqual(first.destination, "Stavanger")
        XCTAssertTrue(first.isRealtime)
        XCTAssertFalse(first.isCancelled)
        XCTAssertEqual(first.delayMinutes, 3)
        XCTAssertTrue(first.isDelayed)
        XCTAssertEqual(first.colourHex, "8DC63F")
        XCTAssertEqual(first.formattedClockTime(), "18:17")

        // Missing expectedDepartureTime falls back to aimedDepartureTime
        let second = departures[1]
        XCTAssertFalse(second.isRealtime)
        XCTAssertTrue(second.isCancelled)
        XCTAssertEqual(second.aimedDepartureTime, second.expectedDepartureTime)
        XCTAssertEqual(second.delayMinutes, 0)
        XCTAssertEqual(second.resolvedColourHex, "8DC63F")
    }

    func testDecodesStopPlaceMetadata() throws {
        let json = """
        {
          "data": {
            "stopPlace": {
              "id": "NSR:StopPlace:702",
              "name": "Sandnes sentrum stasjon",
              "latitude": 58.852305,
              "longitude": 5.736575,
              "quays": [
                {
                  "id": "NSR:Quay:1145",
                  "name": "Sandnes sentrum stasjon",
                  "publicCode": "5",
                  "description": null,
                  "lines": [
                    {
                      "id": "GOA:Line:59",
                      "publicCode": "L5",
                      "name": "Jærbanen",
                      "transportMode": "rail",
                      "presentation": { "colour": "8DC63F", "textColour": "FFFFFF" }
                    }
                  ]
                },
                {
                  "id": "NSR:Quay:1146",
                  "name": "Sandnes sentrum stasjon",
                  "publicCode": "6",
                  "description": null,
                  "lines": [
                    {
                      "id": "GOA:Line:59",
                      "publicCode": "L5",
                      "name": "Jærbanen",
                      "transportMode": "rail",
                      "presentation": { "colour": "8DC63F", "textColour": "FFFFFF" }
                    },
                    {
                      "id": "GOA:Line:50",
                      "publicCode": "F5",
                      "name": "Sørtoget",
                      "transportMode": "rail",
                      "presentation": { "colour": "0054A6", "textColour": "FFFFFF" }
                    }
                  ]
                }
              ]
            }
          }
        }
        """.data(using: .utf8)!

        let meta = try EnturDecoder.decodeStopPlaceMetadata(data: json)
        XCTAssertEqual(meta.id, "NSR:StopPlace:702")
        XCTAssertEqual(meta.quays.count, 2)
        XCTAssertEqual(meta.allLines.count, 2)
        XCTAssertEqual(meta.allLines.map(\.publicCode), ["F5", "L5"])
    }

    func testDecodesGeocoderResponse() throws {
        let json = """
        {
          "features": [
            {
              "geometry": { "coordinates": [5.764789, 58.867107] },
              "properties": {
                "id": "NSR:StopPlace:28687",
                "name": "Grevlingveien",
                "locality": "Sandnes",
                "county": "Rogaland",
                "category": ["onstreetBus"]
              }
            }
          ]
        }
        """.data(using: .utf8)!

        let results = try EnturDecoder.decodeGeocoderSearch(data: json)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].id, "NSR:StopPlace:28687")
        XCTAssertEqual(results[0].subtitle, "Sandnes, Rogaland")
        XCTAssertEqual(results[0].coordinate?.latitude, 58.867107)
        XCTAssertEqual(results[0].coordinate?.longitude, 5.764789)
    }

    func testGraphQLErrorThrows() {
        let json = """
        { "errors": [{ "message": "Unknown argument omitNonBoarding" }] }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try EnturDecoder.decodeDepartures(data: json)) { error in
            guard case EnturError.graphQLError(let msg) = error else {
                return XCTFail("Expected graphQLError, got \(error)")
            }
            XCTAssertTrue(msg.contains("omitNonBoarding"))
        }
    }
}
