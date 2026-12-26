import Foundation

public struct ProfileDistance: Identifiable, Equatable, Sendable {
    public let profile: CommuteProfile
    public let distance: Double

    public var id: UUID { profile.id }

    public init(profile: CommuteProfile, distance: Double) {
        self.profile = profile
        self.distance = distance
    }
}

public enum ProfileResolver {
    public static func resolve(
        configuration: PendlConfiguration,
        currentCoordinate: GeoCoordinate? = nil,
        hysteresisMeters: Double = PendlConstants.forusHysteresisMeters
    ) -> ResolvedProfile? {
        guard !configuration.profiles.isEmpty else { return nil }

        // 1. Explicit manual override always wins if the profile still exists.
        if case .manual(let profileId) = configuration.selectionMode,
           let manualProfile = configuration.profiles.first(where: { $0.id == profileId }) {
            let distance: Double?
            if let coord = currentCoordinate ?? configuration.lastKnownCoordinate,
               let loc = manualProfile.location {
                distance = coord.distance(to: loc.coordinate)
            } else {
                distance = nil
            }
            return ResolvedProfile(profile: manualProfile, reason: .manualOverride, distanceMeters: distance)
        }

        // 2. Automatic resolution using live or last-known coordinate.
        let coordinate = currentCoordinate ?? configuration.lastKnownCoordinate
        if let coordinate {
            let measured = distancesToProfiles(from: coordinate, profiles: configuration.profiles)
            if !measured.isEmpty {
                let inside = measured.filter { entry in
                    guard let radius = entry.profile.location?.radiusMeters else { return false }
                    return entry.distance <= radius
                }

                if !inside.isEmpty {
                    let closestInside = inside[0]
                    if let previousProfileId = configuration.lastDetectedProfileId,
                       previousProfileId != closestInside.profile.id,
                       let previous = measured.first(where: { $0.profile.id == previousProfileId }),
                       previous.distance - closestInside.distance <= hysteresisMeters {
                        return ResolvedProfile(
                            profile: previous.profile,
                            reason: .hysteresisKeptPrevious,
                            distanceMeters: previous.distance
                        )
                    }
                    return ResolvedProfile(
                        profile: closestInside.profile,
                        reason: .insideRadius,
                        distanceMeters: closestInside.distance
                    )
                }

                let chosen = pickWithHysteresis(
                    candidates: measured,
                    previousProfileId: configuration.lastDetectedProfileId,
                    hysteresisMeters: hysteresisMeters
                )
                let reason: ProfileResolutionReason = (chosen.usedHysteresis) ? .hysteresisKeptPrevious : .nearestProfile
                return ResolvedProfile(
                    profile: chosen.entry.profile,
                    reason: reason,
                    distanceMeters: chosen.entry.distance
                )
            }
        }

        // 3. No GPS fix available: fall back to last detected profile, then first profile.
        if let lastId = configuration.lastDetectedProfileId,
           let previous = configuration.profiles.first(where: { $0.id == lastId }) {
            return ResolvedProfile(profile: previous, reason: .lastDetectedFallback, distanceMeters: nil)
        }

        return ResolvedProfile(profile: configuration.profiles[0], reason: .defaultFallback, distanceMeters: nil)
    }

    public static func distancesToProfiles(
        from coordinate: GeoCoordinate,
        profiles: [CommuteProfile]
    ) -> [ProfileDistance] {
        profiles
            .compactMap { profile -> ProfileDistance? in
                guard let loc = profile.location else { return nil }
                return ProfileDistance(profile: profile, distance: coordinate.distance(to: loc.coordinate))
            }
            .sorted { $0.distance < $1.distance }
    }

    private static func pickWithHysteresis(
        candidates: [ProfileDistance],
        previousProfileId: UUID?,
        hysteresisMeters: Double
    ) -> (entry: ProfileDistance, usedHysteresis: Bool) {
        let closest = candidates[0]
        guard let previousProfileId,
              candidates.count >= 2,
              closest.profile.id != previousProfileId,
              let previous = candidates.first(where: { $0.profile.id == previousProfileId }) else {
            return (closest, false)
        }

        // If the previous profile is nearly tied with the closest profile (e.g. Forus boundary),
        // keep the previous profile to avoid rapid switching between Sandnes and Stavanger.
        if previous.distance - closest.distance <= hysteresisMeters {
            return (previous, true)
        }
        return (closest, false)
    }
}
