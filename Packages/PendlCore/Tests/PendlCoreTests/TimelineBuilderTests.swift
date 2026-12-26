import XCTest
@testable import PendlCore

final class TimelineBuilderTests: XCTestCase {
    func testGeneratesEntriesAfterDeparturesAndClampsRefresh() {
        let now = Date(timeIntervalSince1970: 1_766_768_400)
        let routeId = UUID()
        let deps = [3, 8, 13, 30].map { minutes in
            Departure(
                lineId: "GOA:Line:59",
                linePublicCode: "L5",
                transportMode: .rail,
                destination: "Stavanger",
                aimedDepartureTime: now.addingTimeInterval(TimeInterval(minutes * 60)),
                expectedDepartureTime: now.addingTimeInterval(TimeInterval(minutes * 60)),
                isRealtime: true
            )
        }
        let snapshot = RouteDepartureSnapshot(routeId: routeId, departures: deps, fetchedAt: now)
        let schedule = TimelineBuilder.entryDates(from: [snapshot], now: now)

        XCTAssertEqual(schedule.entries.first, now)
        XCTAssertLessThanOrEqual(schedule.entries.count, 12)
        // Should contain an entry shortly after the 3-minute departure
        let expectedAfterFirst = now.addingTimeInterval(3 * 60 + 15)
        XCTAssertTrue(schedule.entries.contains { abs($0.timeIntervalSince(expectedAfterFirst)) < 1 })

        // 3rd departure is at +13 min, so nextRefresh should be 13m30s (within [5m, 20m])
        XCTAssertEqual(schedule.nextRefresh.timeIntervalSince(now), 13 * 60 + 30, accuracy: 1)
    }

    func testEmptySnapshotsUsesDefaultRefreshWithinBounds() {
        let now = Date(timeIntervalSince1970: 1_766_768_400)
        let schedule = TimelineBuilder.entryDates(from: [], now: now)
        XCTAssertEqual(schedule.entries.first, now)
        XCTAssertEqual(schedule.nextRefresh.timeIntervalSince(now), 12 * 60, accuracy: 1)
    }
}
