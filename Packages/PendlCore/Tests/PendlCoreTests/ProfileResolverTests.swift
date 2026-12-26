import XCTest
@testable import PendlCore

final class ProfileResolverTests: XCTestCase {
    func testResolvesSandnesAtGrevlingveien() {
        let config = DefaultConfiguration.make()
        let grevlingveien = GeoCoordinate(latitude: 58.867107, longitude: 5.764789)
        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: grevlingveien)
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.sandnesProfileId)
        XCTAssertEqual(resolved?.reason, .insideRadius)
    }

    func testResolvesStavangerAtStasjon() {
        let config = DefaultConfiguration.make()
        let stavanger = GeoCoordinate(latitude: 58.966568, longitude: 5.732616)
        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: stavanger)
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.stavangerProfileId)
        XCTAssertEqual(resolved?.reason, .insideRadius)
    }

    func testManualOverrideWinsOverLocation() {
        var config = DefaultConfiguration.make()
        config.selectionMode = .manual(DefaultConfiguration.stavangerProfileId)
        let grevlingveien = GeoCoordinate(latitude: 58.867107, longitude: 5.764789)
        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: grevlingveien)
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.stavangerProfileId)
        XCTAssertEqual(resolved?.reason, .manualOverride)
    }

    func testForusBoundaryHysteresisKeepsPreviousProfile() {
        var config = DefaultConfiguration.make()
        config.lastDetectedProfileId = DefaultConfiguration.sandnesProfileId

        let sandnesLoc = config.profiles[0].location!.coordinate
        let stavangerLoc = config.profiles[1].location!.coordinate

        // Compute midpoint and nudge slightly toward Stavanger (~100 m north), still within 400 m deadband
        let midLat = (sandnesLoc.latitude + stavangerLoc.latitude) / 2.0
        let midLon = (sandnesLoc.longitude + stavangerLoc.longitude) / 2.0
        let nearMidpointSlightlyNorth = GeoCoordinate(latitude: midLat + 0.001, longitude: midLon)

        let resolved = ProfileResolver.resolve(
            configuration: config,
            currentCoordinate: nearMidpointSlightlyNorth,
            hysteresisMeters: 400
        )
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.sandnesProfileId)
        XCTAssertEqual(resolved?.reason, .hysteresisKeptPrevious)
    }

    func testFallbackWithoutLocationUsesLastDetectedProfile() {
        var config = DefaultConfiguration.make()
        config.lastKnownCoordinate = nil
        config.lastDetectedProfileId = DefaultConfiguration.stavangerProfileId

        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: nil)
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.stavangerProfileId)
        XCTAssertEqual(resolved?.reason, .lastDetectedFallback)
    }

    func testFallbackWithoutLocationOrHistoryUsesFirstProfile() {
        var config = DefaultConfiguration.make()
        config.lastKnownCoordinate = nil
        config.lastDetectedProfileId = nil

        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: nil)
        XCTAssertEqual(resolved?.profile.id, DefaultConfiguration.sandnesProfileId)
        XCTAssertEqual(resolved?.reason, .defaultFallback)
    }
}
