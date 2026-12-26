import Foundation

public enum DefaultConfiguration {
    // Deterministic UUIDs so deep links, cache keys, and tests remain stable across launches.
    public static let sandnesProfileId = UUID(uuidString: "11111111-1111-4111-8111-111111111101")!
    public static let stavangerProfileId = UUID(uuidString: "11111111-1111-4111-8111-111111111102")!

    public static let sandnesGrevlingveien26Id = UUID(uuidString: "22222222-2222-4222-8222-222222222201")!
    public static let sandnesSentrumL5Id = UUID(uuidString: "22222222-2222-4222-8222-222222222202")!
    public static let sandnesRuten26Id = UUID(uuidString: "22222222-2222-4222-8222-222222222203")!

    public static let stavangerStasjonL5Id = UUID(uuidString: "22222222-2222-4222-8222-222222222204")!
    public static let stavangerRuten26Id = UUID(uuidString: "22222222-2222-4222-8222-222222222205")!

    // Verified Entur NSR StopPlace / Quay / Line IDs (checked against Journey Planner v3).
    public static let grevlingveienStopId = "NSR:StopPlace:28687"
    public static let grevlingveienQuayAId = "NSR:Quay:49270"   // toward Sandnes via Sandvika
    public static let grevlingveienQuayBId = "NSR:Quay:49269"   // toward Åsveien

    public static let sandnesSentrumStopId = "NSR:StopPlace:702"
    public static let sandnesSentrumSpor5Id = "NSR:Quay:1145"   // toward Stavanger

    public static let sandnesRutenStopId = "NSR:StopPlace:60623"
    public static let stavangerStasjonStopId = "NSR:StopPlace:61291"

    public static let kolumbusLine26Id = "KOL:Line:8_2005"
    public static let goAheadLineL5Id = "GOA:Line:59"

    public static func make() -> PendlConfiguration {
        let sandnes = CommuteProfile(
            id: sandnesProfileId,
            name: "Sandnes",
            symbolName: "house.fill",
            location: ProfileLocation(
                // Centered between Grevlingveien and Sandnes sentrum
                coordinate: GeoCoordinate(latitude: 58.8597, longitude: 5.7507),
                radiusMeters: 4_500
            ),
            routes: [
                RouteWatch(
                    id: sandnesGrevlingveien26Id,
                    stopPlaceId: grevlingveienStopId,
                    stopName: "Grevlingveien",
                    quayId: grevlingveienQuayAId,
                    quayPublicCode: "A",
                    lineId: kolumbusLine26Id,
                    linePublicCode: "26",
                    transportMode: .bus,
                    directionHint: "Sandnes via Sandvika",
                    accentHex: "00875A",
                    textHex: "FFFFFF"
                ),
                RouteWatch(
                    id: sandnesSentrumL5Id,
                    stopPlaceId: sandnesSentrumStopId,
                    stopName: "Sandnes sentrum stasjon",
                    quayId: sandnesSentrumSpor5Id,
                    quayPublicCode: "5",
                    lineId: goAheadLineL5Id,
                    linePublicCode: "L5",
                    transportMode: .rail,
                    customTitle: "Sandnes sentrum",
                    directionHint: "Stavanger",
                    accentHex: "8DC63F",
                    textHex: "FFFFFF"
                ),
                RouteWatch(
                    id: sandnesRuten26Id,
                    stopPlaceId: sandnesRutenStopId,
                    stopName: "Sandnes bussterminal Ruten",
                    quayId: nil, // Keep unpinned so bay changes remain resilient; show live bay code
                    quayPublicCode: nil,
                    lineId: kolumbusLine26Id,
                    linePublicCode: "26",
                    transportMode: .bus,
                    customTitle: "Ruten",
                    directionHint: "Åsveien via Sandvika",
                    accentHex: "00875A",
                    textHex: "FFFFFF"
                )
            ]
        )

        let stavanger = CommuteProfile(
            id: stavangerProfileId,
            name: "Stavanger",
            symbolName: "building.2.fill",
            location: ProfileLocation(
                coordinate: GeoCoordinate(latitude: 58.966568, longitude: 5.732616),
                radiusMeters: 6_000
            ),
            routes: [
                RouteWatch(
                    id: stavangerStasjonL5Id,
                    stopPlaceId: stavangerStasjonStopId,
                    stopName: "Stavanger stasjon",
                    quayId: nil, // L5 departs from spor 1, 3, or 4 depending on trip
                    quayPublicCode: nil,
                    lineId: goAheadLineL5Id,
                    linePublicCode: "L5",
                    transportMode: .rail,
                    directionHint: "Egersund / Nærbø",
                    accentHex: "8DC63F",
                    textHex: "FFFFFF"
                ),
                RouteWatch(
                    id: stavangerRuten26Id,
                    stopPlaceId: sandnesRutenStopId,
                    stopName: "Sandnes bussterminal Ruten",
                    quayId: nil,
                    quayPublicCode: nil,
                    lineId: kolumbusLine26Id,
                    linePublicCode: "26",
                    transportMode: .bus,
                    customTitle: "Ruten",
                    directionHint: "Åsveien via Sandvika",
                    accentHex: "00875A",
                    textHex: "FFFFFF"
                )
            ]
        )

        return PendlConfiguration(
            profiles: [sandnes, stavanger],
            selectionMode: .automatic,
            lastDetectedProfileId: sandnesProfileId,
            smallWidgetRouteId: sandnesSentrumL5Id,
            clientName: PendlConstants.defaultClientName
        )
    }

    /// Sample departures for WidgetKit placeholder/preview rendering.
    public static func sampleSnapshots(now: Date = Date()) -> [UUID: RouteDepartureSnapshot] {
        func makeDep(
            lineId: String,
            code: String,
            mode: TransportMode,
            dest: String,
            quay: String?,
            inMinutes: Int,
            delayMinutes: Int = 0,
            realtime: Bool = true
        ) -> Departure {
            let aimed = now.addingTimeInterval(TimeInterval(inMinutes * 60))
            let expected = aimed.addingTimeInterval(TimeInterval(delayMinutes * 60))
            return Departure(
                lineId: lineId,
                linePublicCode: code,
                transportMode: mode,
                destination: dest,
                quayPublicCode: quay,
                aimedDepartureTime: aimed,
                expectedDepartureTime: expected,
                isRealtime: realtime,
                isCancelled: false,
                colourHex: mode.defaultColourHex,
                textColourHex: "FFFFFF"
            )
        }

        return [
            sandnesGrevlingveien26Id: RouteDepartureSnapshot(
                routeId: sandnesGrevlingveien26Id,
                departures: [
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Sandnes via Sandvika", quay: "A", inMinutes: 4),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Sandnes via Sandvika", quay: "A", inMinutes: 34, realtime: false),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Sandnes via Sandvika", quay: "A", inMinutes: 64, realtime: false)
                ],
                fetchedAt: now
            ),
            sandnesSentrumL5Id: RouteDepartureSnapshot(
                routeId: sandnesSentrumL5Id,
                departures: [
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Stavanger", quay: "5", inMinutes: 7, delayMinutes: 2),
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Stavanger", quay: "5", inMinutes: 22),
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Stavanger", quay: "5", inMinutes: 37, realtime: false)
                ],
                fetchedAt: now
            ),
            sandnesRuten26Id: RouteDepartureSnapshot(
                routeId: sandnesRuten26Id,
                departures: [
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 11),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 41, realtime: false),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 71, realtime: false)
                ],
                fetchedAt: now
            ),
            stavangerStasjonL5Id: RouteDepartureSnapshot(
                routeId: stavangerStasjonL5Id,
                departures: [
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Egersund", quay: "3", inMinutes: 6),
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Nærbø", quay: "1", inMinutes: 21),
                    makeDep(lineId: goAheadLineL5Id, code: "L5", mode: .rail, dest: "Egersund", quay: "3", inMinutes: 36, realtime: false)
                ],
                fetchedAt: now
            ),
            stavangerRuten26Id: RouteDepartureSnapshot(
                routeId: stavangerRuten26Id,
                departures: [
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 18),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 48, realtime: false),
                    makeDep(lineId: kolumbusLine26Id, code: "26", mode: .bus, dest: "Åsveien via Sandvika", quay: "4", inMinutes: 78, realtime: false)
                ],
                fetchedAt: now
            )
        ]
    }
}
