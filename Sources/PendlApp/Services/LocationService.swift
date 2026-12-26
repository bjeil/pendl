import CoreLocation
import Foundation
import Observation
import PendlCore
import WidgetKit

@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let store: SharedStore

    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var lastCoordinate: GeoCoordinate?
    var lastUpdated: Date?
    var lastError: String?

    var onProfileLocationChanged: ((ResolvedProfile?) -> Void)?

    init(store: SharedStore = .shared) {
        self.store = store
        let config = store.loadConfiguration()
        self.lastCoordinate = config.lastKnownCoordinate
        self.lastUpdated = config.lastLocationUpdate
        super.init()

        self.authorizationStatus = manager.authorizationStatus

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 150
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    var authorizationLabel: String {
        switch authorizationStatus {
        case .notDetermined:
            return "Ikke spurt ennå"
        case .restricted:
            return "Begrenset"
        case .denied:
            return "Avslått"
        case .authorizedWhenInUse:
            return "Ved bruk av appen"
        case .authorizedAlways:
            return "Alltid (støtter bakgrunnsbytte)"
        @unknown default:
            return "Ukjent"
        }
    }

    func requestWhenInUseAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func requestAlwaysAuthorization() {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            manager.requestAlwaysAuthorization()
        }
    }

    func requestSingleLocationUpdate() {
        guard isAuthorized else { return }
        lastError = nil
        manager.requestLocation()
    }

    func updateMonitoring(for profiles: [CommuteProfile]) {
        guard isAuthorized else { return }

        // Remove stale regions
        for region in manager.monitoredRegions {
            if region.identifier.hasPrefix("pendl.profile.") {
                manager.stopMonitoring(for: region)
            }
        }

        if authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
            let maxDistance = manager.maximumRegionMonitoringDistance > 0
                ? manager.maximumRegionMonitoringDistance
                : 50_000

            for profile in profiles.prefix(20) {
                guard let loc = profile.location else { continue }
                let radius = max(100, min(loc.radiusMeters, maxDistance))
                let region = CLCircularRegion(
                    center: CLLocationCoordinate2D(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude),
                    radius: radius,
                    identifier: "pendl.profile.\(profile.id.uuidString)"
                )
                region.notifyOnEntry = true
                region.notifyOnExit = true
                manager.startMonitoring(for: region)
            }
        } else {
            manager.stopMonitoringSignificantLocationChanges()
        }

        if let current = manager.location {
            handleNewLocation(current)
        }
    }

    private func handleNewLocation(_ location: CLLocation) {
        let coord = GeoCoordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        let now = Date()
        let previousConfig = store.loadConfiguration()
        let previousResolved = ProfileResolver.resolve(configuration: previousConfig)

        let updated = store.updateLocation(coord, timestamp: now)
        lastCoordinate = coord
        lastUpdated = now
        lastError = nil

        if previousResolved?.profile.id != updated.resolved?.profile.id {
            WidgetCenter.shared.reloadAllTimelines()
        }
        onProfileLocationChanged?(updated.resolved)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            let config = self.store.loadConfiguration()
            self.updateMonitoring(for: config.profiles)
            if self.isAuthorized {
                self.requestSingleLocationUpdate()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.handleNewLocation(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        Task { @MainActor in
            self.requestSingleLocationUpdate()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        Task { @MainActor in
            self.requestSingleLocationUpdate()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in
            self.lastError = message
        }
    }
}
