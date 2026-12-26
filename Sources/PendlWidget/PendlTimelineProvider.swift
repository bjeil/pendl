import CoreLocation
import Foundation
import PendlCore
import WidgetKit

struct PendlWidgetEntry: TimelineEntry {
    let date: Date
    let profiles: [CommuteProfile]
    let resolvedProfile: ResolvedProfile
    let selectionMode: ProfileSelectionMode
    let snapshots: [UUID: RouteDepartureSnapshot]
    let smallFavoriteRouteId: UUID?
    let lastUpdated: Date?
    let isStale: Bool

    static func placeholder(now: Date = Date()) -> PendlWidgetEntry {
        let config = DefaultConfiguration.make()
        let sandnes = config.profiles[0]
        return PendlWidgetEntry(
            date: now,
            profiles: config.profiles,
            resolvedProfile: ResolvedProfile(profile: sandnes, reason: .insideRadius, distanceMeters: 1200),
            selectionMode: .automatic,
            snapshots: DefaultConfiguration.sampleSnapshots(now: now),
            smallFavoriteRouteId: config.smallWidgetRouteId,
            lastUpdated: now,
            isStale: false
        )
    }

    var smallWidgetRoute: RouteWatch? {
        if let favoriteId = smallFavoriteRouteId,
           let match = resolvedProfile.profile.routes.first(where: { $0.id == favoriteId }) {
            return match
        }
        return resolvedProfile.profile.routes.first
    }
}

struct PendlTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PendlWidgetEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (PendlWidgetEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder())
            return
        }

        let store = SharedStore.shared
        let config = store.loadConfiguration()
        let cache = store.loadCache()
        let now = Date()
        guard let resolved = ProfileResolver.resolve(configuration: config) else {
            completion(.placeholder(now: now))
            return
        }

        completion(
            PendlWidgetEntry(
                date: now,
                profiles: config.profiles,
                resolvedProfile: resolved,
                selectionMode: config.selectionMode,
                snapshots: cache.snapshots,
                smallFavoriteRouteId: config.smallWidgetRouteId,
                lastUpdated: cache.lastUpdated,
                isStale: false
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PendlWidgetEntry>) -> Void) {
        Task {
            let now = Date()
            let store = SharedStore.shared
            var config = store.loadConfiguration()

            // Opportunistically read last cached device location if authorized.
            // Never request authorization from inside a widget extension.
            if let coordinate = Self.readAuthorizedCoordinate() {
                let updated = store.updateLocation(coordinate, timestamp: now)
                config = updated.configuration
            }

            guard let resolved = ProfileResolver.resolve(configuration: config) else {
                let fallback = PendlWidgetEntry.placeholder(now: now)
                completion(Timeline(entries: [fallback], policy: .after(now.addingTimeInterval(15 * 60))))
                return
            }

            let repo = DepartureRepository(store: store)
            let snapshots = await repo.loadDepartures(
                for: resolved.profile.routes,
                count: 12,
                forceRefresh: false,
                now: now
            )

            let cache = store.loadCache()
            let isStale = snapshots.values.contains { $0.errorMessage != nil }
            let schedule = TimelineBuilder.entryDates(from: Array(snapshots.values), now: now)

            let entries = schedule.entries.map { entryDate in
                PendlWidgetEntry(
                    date: entryDate,
                    profiles: config.profiles,
                    resolvedProfile: resolved,
                    selectionMode: config.selectionMode,
                    snapshots: snapshots,
                    smallFavoriteRouteId: config.smallWidgetRouteId,
                    lastUpdated: cache.lastUpdated ?? now,
                    isStale: isStale
                )
            }

            completion(Timeline(entries: entries, policy: .after(schedule.nextRefresh)))
        }
    }

    private static func readAuthorizedCoordinate() -> GeoCoordinate? {
        let manager = CLLocationManager()
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            return nil
        }
        guard let location = manager.location else {
            return nil
        }
        return GeoCoordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
    }
}
