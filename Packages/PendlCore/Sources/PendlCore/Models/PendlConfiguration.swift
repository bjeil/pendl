import Foundation

public struct PendlConfiguration: Codable, Hashable, Sendable {
    public var profiles: [CommuteProfile]
    public var selectionMode: ProfileSelectionMode
    public var lastDetectedProfileId: UUID?
    public var lastKnownCoordinate: GeoCoordinate?
    public var lastLocationUpdate: Date?
    public var smallWidgetRouteId: UUID?
    public var clientName: String

    public init(
        profiles: [CommuteProfile],
        selectionMode: ProfileSelectionMode = .automatic,
        lastDetectedProfileId: UUID? = nil,
        lastKnownCoordinate: GeoCoordinate? = nil,
        lastLocationUpdate: Date? = nil,
        smallWidgetRouteId: UUID? = nil,
        clientName: String = PendlConstants.defaultClientName
    ) {
        self.profiles = profiles
        self.selectionMode = selectionMode
        self.lastDetectedProfileId = lastDetectedProfileId
        self.lastKnownCoordinate = lastKnownCoordinate
        self.lastLocationUpdate = lastLocationUpdate
        self.smallWidgetRouteId = smallWidgetRouteId
        self.clientName = clientName
    }

    public var effectiveClientName: String {
        let trimmed = clientName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? PendlConstants.defaultClientName : trimmed
    }
}
