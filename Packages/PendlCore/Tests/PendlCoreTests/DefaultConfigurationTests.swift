import XCTest
@testable import PendlCore

final class DefaultConfigurationTests: XCTestCase {
    func testDefaultProfilesAndRoutesMatchSpec() {
        let config = DefaultConfiguration.make()
        XCTAssertEqual(config.profiles.count, 2)
        XCTAssertEqual(config.selectionMode, .automatic)
        XCTAssertEqual(config.effectiveClientName, PendlConstants.defaultClientName)

        let sandnes = config.profiles[0]
        XCTAssertEqual(sandnes.name, "Sandnes")
        XCTAssertEqual(sandnes.routes.count, 3)

        // Linje 26 fra Grevlingveien (Quay A default)
        XCTAssertEqual(sandnes.routes[0].stopPlaceId, "NSR:StopPlace:28687")
        XCTAssertEqual(sandnes.routes[0].quayId, "NSR:Quay:49270")
        XCTAssertEqual(sandnes.routes[0].quayPublicCode, "A")
        XCTAssertEqual(sandnes.routes[0].lineId, "KOL:Line:8_2005")
        XCTAssertEqual(sandnes.routes[0].linePublicCode, "26")
        XCTAssertEqual(sandnes.routes[0].transportMode, .bus)

        // L5 fra spor 5 på Sandnes sentrum stasjon
        XCTAssertEqual(sandnes.routes[1].stopPlaceId, "NSR:StopPlace:702")
        XCTAssertEqual(sandnes.routes[1].quayId, "NSR:Quay:1145")
        XCTAssertEqual(sandnes.routes[1].quayPublicCode, "5")
        XCTAssertEqual(sandnes.routes[1].lineId, "GOA:Line:59")
        XCTAssertEqual(sandnes.routes[1].linePublicCode, "L5")
        XCTAssertEqual(sandnes.routes[1].transportMode, .rail)

        // Linje 26 fra Sandnes bussterminal Ruten (unpinned bay)
        XCTAssertEqual(sandnes.routes[2].stopPlaceId, "NSR:StopPlace:60623")
        XCTAssertNil(sandnes.routes[2].quayId)
        XCTAssertEqual(sandnes.routes[2].lineId, "KOL:Line:8_2005")

        let stavanger = config.profiles[1]
        XCTAssertEqual(stavanger.name, "Stavanger")
        XCTAssertEqual(stavanger.routes.count, 2)

        // L5 fra Stavanger stasjon (unpinned track)
        XCTAssertEqual(stavanger.routes[0].stopPlaceId, "NSR:StopPlace:61291")
        XCTAssertNil(stavanger.routes[0].quayId)
        XCTAssertEqual(stavanger.routes[0].lineId, "GOA:Line:59")
        XCTAssertEqual(stavanger.routes[0].transportMode, .rail)

        // Linje 26 fra Sandnes bussterminal Ruten
        XCTAssertEqual(stavanger.routes[1].stopPlaceId, "NSR:StopPlace:60623")
        XCTAssertNil(stavanger.routes[1].quayId)
        XCTAssertEqual(stavanger.routes[1].lineId, "KOL:Line:8_2005")
    }

    func testSampleSnapshotsCoverAllDefaultRoutes() {
        let config = DefaultConfiguration.make()
        let snapshots = DefaultConfiguration.sampleSnapshots()
        for profile in config.profiles {
            for route in profile.routes {
                let snap = snapshots[route.id]
                XCTAssertNotNil(snap)
                XCTAssertEqual(snap?.departures.count, 3)
            }
        }
    }
}
