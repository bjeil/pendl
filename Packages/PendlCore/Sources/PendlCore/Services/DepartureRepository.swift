import Foundation

public struct DepartureRepository: Sendable {
    private let client: EnturClientProtocol
    private let store: SharedStore
    private let cacheTTL: TimeInterval

    public init(
        client: EnturClientProtocol = EnturClient(),
        store: SharedStore = .shared,
        cacheTTL: TimeInterval = PendlConstants.widgetCacheTTL
    ) {
        self.client = client
        self.store = store
        self.cacheTTL = cacheTTL
    }

    /// Loads departures for the requested routes, reusing cached snapshots within `cacheTTL`
    /// unless `forceRefresh` is true. Failed route requests keep previous cached data with an error banner.
    public func loadDepartures(
        for routes: [RouteWatch],
        count: Int = 12,
        forceRefresh: Bool = false,
        now: Date = Date()
    ) async -> [UUID: RouteDepartureSnapshot] {
        guard !routes.isEmpty else { return [:] }

        let config = store.loadConfiguration()
        let clientName = config.effectiveClientName
        var cache = store.loadCache()

        let routesToFetch: [RouteWatch]
        if forceRefresh {
            routesToFetch = routes
        } else {
            routesToFetch = routes.filter { route in
                guard let existing = cache.snapshots[route.id] else { return true }
                return now.timeIntervalSince(existing.fetchedAt) >= cacheTTL || existing.departures.isEmpty
            }
        }

        if routesToFetch.isEmpty {
            var result: [UUID: RouteDepartureSnapshot] = [:]
            for route in routes {
                if let snap = cache.snapshots[route.id] {
                    result[route.id] = snap
                }
            }
            return result
        }

        let client = self.client
        var fetchedAnySuccess = false

        await withTaskGroup(of: (UUID, Result<[Departure], Error>).self) { group in
            for route in routesToFetch {
                group.addTask {
                    do {
                        let departures = try await client.fetchDepartures(
                            for: route,
                            count: count,
                            clientName: clientName
                        )
                        return (route.id, .success(departures))
                    } catch {
                        return (route.id, .failure(error))
                    }
                }
            }

            for await (routeId, outcome) in group {
                switch outcome {
                case .success(let departures):
                    fetchedAnySuccess = true
                    cache.snapshots[routeId] = RouteDepartureSnapshot(
                        routeId: routeId,
                        departures: departures,
                        fetchedAt: now,
                        errorMessage: nil
                    )
                case .failure(let error):
                    let previous = cache.snapshots[routeId]
                    cache.snapshots[routeId] = RouteDepartureSnapshot(
                        routeId: routeId,
                        departures: previous?.departures ?? [],
                        fetchedAt: previous?.fetchedAt ?? now,
                        errorMessage: error.localizedDescription
                    )
                }
            }
        }

        if fetchedAnySuccess {
            cache.lastUpdated = now
        }
        store.saveCache(cache)

        var result: [UUID: RouteDepartureSnapshot] = [:]
        for route in routes {
            if let snap = cache.snapshots[route.id] {
                result[route.id] = snap
            }
        }
        return result
    }

    public func fetchDetailedDepartures(
        for route: RouteWatch,
        count: Int = 25,
        now: Date = Date()
    ) async throws -> RouteDepartureSnapshot {
        let clientName = store.loadConfiguration().effectiveClientName
        let departures = try await client.fetchDepartures(for: route, count: count, clientName: clientName)
        let snapshot = RouteDepartureSnapshot(routeId: route.id, departures: departures, fetchedAt: now, errorMessage: nil)

        var cache = store.loadCache()
        cache.snapshots[route.id] = snapshot
        cache.lastUpdated = now
        store.saveCache(cache)

        return snapshot
    }
}
