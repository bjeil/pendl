import Foundation

public enum PendlConstants {
    public static let appGroupIdentifier = "group.no.bjeil.pendl"
    public static let urlScheme = "pendl"
    public static let defaultClientName = "bjeil-pendl-ios"
    public static let backgroundRefreshTaskIdentifier = "no.bjeil.pendl.refresh"
    public static let widgetKind = "PendlDeparturesWidget"

    /// Cache TTL before the widget performs a fresh Entur API request.
    public static let widgetCacheTTL: TimeInterval = 90

    /// Deadband around the midpoint between two profiles (e.g. Forus boundary between
    /// Sandnes and Stavanger) to prevent flapping when GPS drifts slightly.
    public static let forusHysteresisMeters: Double = 400

    public static let enturGraphQLEndpoint = URL(string: "https://api.entur.io/journey-planner/v3/graphql")!
    public static let enturGeocoderEndpoint = URL(string: "https://api.entur.io/geocoder/v1/autocomplete")!

    public static let osloTimeZone = TimeZone(identifier: "Europe/Oslo") ?? .current
}
