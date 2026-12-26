import Foundation

public struct GeoCoordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Great-circle distance in meters using the Haversine formula.
    public func distance(to other: GeoCoordinate) -> Double {
        let earthRadiusMeters = 6_371_000.0
        let lat1 = latitude * .pi / 180.0
        let lat2 = other.latitude * .pi / 180.0
        let deltaLat = (other.latitude - latitude) * .pi / 180.0
        let deltaLon = (other.longitude - longitude) * .pi / 180.0

        let sinHalfLat = sin(deltaLat / 2.0)
        let sinHalfLon = sin(deltaLon / 2.0)
        let a = sinHalfLat * sinHalfLat + cos(lat1) * cos(lat2) * sinHalfLon * sinHalfLon
        let c = 2.0 * atan2(sqrt(a), sqrt(max(0.0, 1.0 - a)))
        return earthRadiusMeters * c
    }
}

public struct ProfileLocation: Codable, Hashable, Sendable {
    public var coordinate: GeoCoordinate
    public var radiusMeters: Double

    public init(coordinate: GeoCoordinate, radiusMeters: Double) {
        self.coordinate = coordinate
        self.radiusMeters = radiusMeters
    }
}

public struct CommuteProfile: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var symbolName: String
    public var location: ProfileLocation?
    public var routes: [RouteWatch]

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "location.fill",
        location: ProfileLocation? = nil,
        routes: [RouteWatch] = []
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.location = location
        self.routes = routes
    }
}

public enum ProfileSelectionMode: Codable, Hashable, Sendable {
    case automatic
    case manual(UUID)

    public var isAutomatic: Bool {
        if case .automatic = self { return true }
        return false
    }

    public var manualProfileId: UUID? {
        if case .manual(let id) = self { return id }
        return nil
    }
}

public enum ProfileResolutionReason: String, Codable, Sendable {
    case manualOverride
    case insideRadius
    case nearestProfile
    case hysteresisKeptPrevious
    case lastDetectedFallback
    case defaultFallback

    public var localizedLabel: String {
        switch self {
        case .manualOverride:
            return "Manuelt valgt"
        case .insideRadius:
            return "Innenfor område"
        case .nearestProfile:
            return "Nærmeste profil"
        case .hysteresisKeptPrevious:
            return "Beholdt (grenseområde)"
        case .lastDetectedFallback:
            return "Sist kjente profil"
        case .defaultFallback:
            return "Standardprofil"
        }
    }
}

public struct ResolvedProfile: Equatable, Sendable {
    public var profile: CommuteProfile
    public var reason: ProfileResolutionReason
    public var distanceMeters: Double?

    public init(
        profile: CommuteProfile,
        reason: ProfileResolutionReason,
        distanceMeters: Double? = nil
    ) {
        self.profile = profile
        self.reason = reason
        self.distanceMeters = distanceMeters
    }

    public var formattedDistance: String? {
        guard let distanceMeters else { return nil }
        if distanceMeters < 1000 {
            return "\(Int(distanceMeters.rounded())) m"
        }
        let km = distanceMeters / 1000.0
        return String(format: "%.1f km", km).replacingOccurrences(of: ".", with: ",")
    }
}
