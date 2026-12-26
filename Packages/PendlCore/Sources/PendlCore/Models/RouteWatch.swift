import Foundation

public enum TransportMode: String, Codable, Hashable, Sendable, CaseIterable {
    case bus
    case rail
    case tram
    case metro
    case water
    case coach
    case unknown

    public init(enturValue: String?) {
        switch enturValue?.lowercased() {
        case "bus":
            self = .bus
        case "rail":
            self = .rail
        case "tram":
            self = .tram
        case "metro":
            self = .metro
        case "water":
            self = .water
        case "coach":
            self = .coach
        default:
            self = .unknown
        }
    }

    public var localizedLabel: String {
        switch self {
        case .bus: return "Buss"
        case .rail: return "Tog"
        case .tram: return "Trikk"
        case .metro: return "T-bane"
        case .water: return "Ferje / båt"
        case .coach: return "Ekspressbuss"
        case .unknown: return "Kollektiv"
        }
    }

    public var symbolName: String {
        switch self {
        case .bus, .coach: return "bus.fill"
        case .rail: return "tram.fill"
        case .tram: return "lightrail.fill"
        case .metro: return "tram.tunnel.fill"
        case .water: return "ferry.fill"
        case .unknown: return "figure.walk"
        }
    }

    public var defaultColourHex: String {
        switch self {
        case .bus: return "00875A"     // Kolumbus green fallback
        case .rail: return "8DC63F"    // Go-Ahead Jærbanen L5 green
        case .tram: return "E67E22"
        case .metro: return "D9534F"
        case .water: return "0077B6"
        case .coach: return "5C6BC0"
        case .unknown: return "0A66C2"
        }
    }

    public var defaultTextColourHex: String {
        "FFFFFF"
    }

    public func platformLabel(for publicCode: String) -> String {
        switch self {
        case .rail:
            return "Spor \(publicCode)"
        case .water:
            return "Kai \(publicCode)"
        default:
            return "Pl. \(publicCode)"
        }
    }
}

public struct RouteWatch: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var stopPlaceId: String
    public var stopName: String
    public var quayId: String?
    public var quayPublicCode: String?
    public var lineId: String?
    public var linePublicCode: String?
    public var transportMode: TransportMode
    public var customTitle: String?
    public var directionHint: String?
    public var accentHex: String?
    public var textHex: String?

    public init(
        id: UUID = UUID(),
        stopPlaceId: String,
        stopName: String,
        quayId: String? = nil,
        quayPublicCode: String? = nil,
        lineId: String? = nil,
        linePublicCode: String? = nil,
        transportMode: TransportMode = .unknown,
        customTitle: String? = nil,
        directionHint: String? = nil,
        accentHex: String? = nil,
        textHex: String? = nil
    ) {
        self.id = id
        self.stopPlaceId = stopPlaceId
        self.stopName = stopName
        self.quayId = quayId
        self.quayPublicCode = quayPublicCode
        self.lineId = lineId
        self.linePublicCode = linePublicCode
        self.transportMode = transportMode
        self.customTitle = customTitle
        self.directionHint = directionHint
        self.accentHex = accentHex
        self.textHex = textHex
    }

    public var displayTitle: String {
        if let customTitle, !customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return customTitle
        }
        return stopName
    }

    public var quayLabel: String? {
        guard let quayPublicCode, !quayPublicCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return transportMode.platformLabel(for: quayPublicCode)
    }

    public var badgeText: String {
        if let linePublicCode, !linePublicCode.isEmpty {
            return linePublicCode
        }
        return transportMode.localizedLabel
    }

    public var resolvedAccentHex: String {
        if let accentHex, !accentHex.isEmpty {
            return accentHex
        }
        return transportMode.defaultColourHex
    }

    public var resolvedTextHex: String {
        if let textHex, !textHex.isEmpty {
            return textHex
        }
        return transportMode.defaultTextColourHex
    }
}
