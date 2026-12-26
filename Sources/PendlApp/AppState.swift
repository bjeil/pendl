import Foundation
import Observation
import PendlCore
import WidgetKit

enum AppTab: Hashable {
    case departures
    case profiles
    case settings
}

struct RouteNavigationTarget: Hashable, Identifiable {
    let profileId: UUID
    let routeId: UUID

    var id: String {
        "\(profileId.uuidString)-\(routeId.uuidString)"
    }
}

@MainActor
@Observable
final class AppState {
    let store: SharedStore
    let enturClient: EnturClient
    let repository: DepartureRepository
    let locationService: LocationService

    var configuration: PendlConfiguration
    var snapshots: [UUID: RouteDepartureSnapshot]
    var lastUpdated: Date?
    var isRefreshing: Bool = false
    var errorMessage: String?

    var activeTab: AppTab = .departures
    var navigationPath: [RouteNavigationTarget] = []

    init(
        store: SharedStore = .shared,
        enturClient: EnturClient = EnturClient()
    ) {
        self.store = store
        self.enturClient = enturClient
        self.repository = DepartureRepository(client: enturClient, store: store)
        self.locationService = LocationService(store: store)

        let loadedConfig = store.loadConfiguration()
        let loadedCache = store.loadCache()
        self.configuration = loadedConfig
        self.snapshots = loadedCache.snapshots
        self.lastUpdated = loadedCache.lastUpdated

        self.locationService.onProfileLocationChanged = { [weak self] _ in
            guard let self else { return }
            self.configuration = self.store.loadConfiguration()
            Task {
                await self.refresh(force: false)
            }
        }
    }

    var resolvedProfile: ResolvedProfile? {
        ProfileResolver.resolve(
            configuration: configuration,
            currentCoordinate: locationService.lastCoordinate ?? configuration.lastKnownCoordinate
        )
    }

    var activeProfile: CommuteProfile? {
        resolvedProfile?.profile
    }

    func profile(for id: UUID) -> CommuteProfile? {
        configuration.profiles.first(where: { $0.id == id })
    }

    func route(profileId: UUID, routeId: UUID) -> (profile: CommuteProfile, route: RouteWatch)? {
        guard let profile = profile(for: profileId),
              let route = profile.routes.first(where: { $0.id == routeId }) else {
            return nil
        }
        return (profile, route)
    }

    func onBecomeActive() {
        configuration = store.loadConfiguration()
        let cache = store.loadCache()
        snapshots = cache.snapshots
        lastUpdated = cache.lastUpdated

        locationService.updateMonitoring(for: configuration.profiles)
        if locationService.isAuthorized {
            locationService.requestSingleLocationUpdate()
        }

        Task {
            await refresh(force: false)
        }
    }

    func refresh(force: Bool) async {
        guard let profile = activeProfile else { return }
        if isRefreshing && !force { return }

        isRefreshing = true
        errorMessage = nil

        let updated = await repository.loadDepartures(
            for: profile.routes,
            count: 15,
            forceRefresh: force
        )
        for (id, snapshot) in updated {
            snapshots[id] = snapshot
        }

        let cache = store.loadCache()
        lastUpdated = cache.lastUpdated

        if let firstError = updated.values.compactMap(\.errorMessage).first {
            errorMessage = firstError
        }

        isRefreshing = false
        WidgetCenter.shared.reloadAllTimelines()
    }

    func selectMode(_ mode: ProfileSelectionMode) {
        configuration.selectionMode = mode
        persistConfiguration(reloadDepartures: true)
    }

    func saveProfile(_ profile: CommuteProfile) {
        if let index = configuration.profiles.firstIndex(where: { $0.id == profile.id }) {
            configuration.profiles[index] = profile
        } else {
            configuration.profiles.append(profile)
        }
        persistConfiguration(reloadDepartures: true)
    }

    func deleteProfile(id: UUID) {
        guard configuration.profiles.count > 1 else { return }
        configuration.profiles.removeAll { $0.id == id }
        if case .manual(let selectedId) = configuration.selectionMode, selectedId == id {
            configuration.selectionMode = .automatic
        }
        if configuration.lastDetectedProfileId == id {
            configuration.lastDetectedProfileId = configuration.profiles.first?.id
        }
        persistConfiguration(reloadDepartures: true)
    }

    func addRoute(_ route: RouteWatch, to profileId: UUID) {
        guard let index = configuration.profiles.firstIndex(where: { $0.id == profileId }) else { return }
        configuration.profiles[index].routes.append(route)
        if configuration.smallWidgetRouteId == nil {
            configuration.smallWidgetRouteId = route.id
        }
        persistConfiguration(reloadDepartures: true)
    }

    func deleteRoute(id: UUID, from profileId: UUID) {
        guard let index = configuration.profiles.firstIndex(where: { $0.id == profileId }) else { return }
        configuration.profiles[index].routes.removeAll { $0.id == id }
        if configuration.smallWidgetRouteId == id {
            configuration.smallWidgetRouteId = configuration.profiles.flatMap(\.routes).first?.id
        }
        persistConfiguration(reloadDepartures: false)
    }

    func moveRoutes(in profileId: UUID, from source: IndexSet, to destination: Int) {
        guard let index = configuration.profiles.firstIndex(where: { $0.id == profileId }) else { return }
        var routes = configuration.profiles[index].routes
        let itemsToMove = source.sorted().map { routes[$0] }
        for offset in source.sorted(by: >) {
            routes.remove(at: offset)
        }
        let priorRemovedCount = source.filter { $0 < destination }.count
        let insertIndex = min(max(0, destination - priorRemovedCount), routes.count)
        routes.insert(contentsOf: itemsToMove, at: insertIndex)
        configuration.profiles[index].routes = routes
        persistConfiguration(reloadDepartures: false)
    }

    func setSmallWidgetFavorite(_ routeId: UUID) {
        configuration.smallWidgetRouteId = routeId
        persistConfiguration(reloadDepartures: false)
    }

    func updateClientName(_ name: String) {
        configuration.clientName = name
        persistConfiguration(reloadDepartures: false)
    }

    func resetToDefaults() {
        var defaults = DefaultConfiguration.make()
        defaults.lastKnownCoordinate = configuration.lastKnownCoordinate
        defaults.lastLocationUpdate = configuration.lastLocationUpdate
        configuration = defaults
        persistConfiguration(reloadDepartures: true)
    }

    func handleDeepLink(_ url: URL) {
        guard let link = DeepLink.parse(url) else { return }
        activeTab = .departures

        switch link {
        case .profile(let profileId):
            if profile(for: profileId) != nil {
                configuration.selectionMode = .manual(profileId)
                persistConfiguration(reloadDepartures: true)
                navigationPath = []
            }
        case .route(let profileId, let routeId):
            if route(profileId: profileId, routeId: routeId) != nil {
                navigationPath = [RouteNavigationTarget(profileId: profileId, routeId: routeId)]
            }
        }
    }

    private func persistConfiguration(reloadDepartures: Bool) {
        store.saveConfiguration(configuration)
        locationService.updateMonitoring(for: configuration.profiles)
        WidgetCenter.shared.reloadAllTimelines()

        if reloadDepartures {
            Task {
                await refresh(force: false)
            }
        }
    }
}
