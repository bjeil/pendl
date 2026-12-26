import Foundation

public struct StopSearchResult: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var locality: String?
    public var county: String?
    public var coordinate: GeoCoordinate?
    public var categories: [String]

    public init(
        id: String,
        name: String,
        locality: String? = nil,
        county: String? = nil,
        coordinate: GeoCoordinate? = nil,
        categories: [String] = []
    ) {
        self.id = id
        self.name = name
        self.locality = locality
        self.county = county
        self.coordinate = coordinate
        self.categories = categories
    }

    public var subtitle: String {
        [locality, county]
            .compactMap { value -> String? in
                guard let value, !value.isEmpty else { return nil }
                return value
            }
            .joined(separator: ", ")
    }
}

public struct LineMetadata: Identifiable, Hashable, Sendable {
    public var id: String
    public var publicCode: String
    public var name: String
    public var transportMode: TransportMode
    public var colourHex: String?
    public var textColourHex: String?

    public init(
        id: String,
        publicCode: String,
        name: String,
        transportMode: TransportMode,
        colourHex: String? = nil,
        textColourHex: String? = nil
    ) {
        self.id = id
        self.publicCode = publicCode
        self.name = name
        self.transportMode = transportMode
        self.colourHex = colourHex
        self.textColourHex = textColourHex
    }

    public var resolvedColourHex: String {
        if let colourHex, !colourHex.isEmpty {
            return colourHex
        }
        return transportMode.defaultColourHex
    }
}

public struct QuayMetadata: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var publicCode: String?
    public var description: String?
    public var lines: [LineMetadata]

    public init(
        id: String,
        name: String,
        publicCode: String? = nil,
        description: String? = nil,
        lines: [LineMetadata] = []
    ) {
        self.id = id
        self.name = name
        self.publicCode = publicCode
        self.description = description
        self.lines = lines
    }

    public func displayLabel(preferredMode: TransportMode = .unknown) -> String {
        let base: String
        if let publicCode, !publicCode.isEmpty {
            let inferredMode = lines.first?.transportMode ?? preferredMode
            base = inferredMode.platformLabel(for: publicCode)
        } else {
            base = "Plattform"
        }
        if let description, !description.isEmpty {
            return "\(base) · \(description)"
        }
        return base
    }
}

public struct StopPlaceMetadata: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var coordinate: GeoCoordinate?
    public var quays: [QuayMetadata]

    public init(
        id: String,
        name: String,
        coordinate: GeoCoordinate? = nil,
        quays: [QuayMetadata] = []
    ) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        self.quays = quays
    }

    /// Unique sorted list of all lines serving any quay of this stop place.
    public var allLines: [LineMetadata] {
        var seen: [String: LineMetadata] = [:]
        for quay in quays {
            for line in quay.lines {
                seen[line.id] = line
            }
        }
        return seen.values.sorted { lhs, rhs in
            lhs.publicCode.localizedStandardCompare(rhs.publicCode) == .orderedAscending
        }
    }
}
