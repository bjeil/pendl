import Foundation

public struct Departure: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var lineId: String
    public var linePublicCode: String
    public var transportMode: TransportMode
    public var destination: String
    public var quayId: String?
    public var quayPublicCode: String?
    public var aimedDepartureTime: Date
    public var expectedDepartureTime: Date
    public var isRealtime: Bool
    public var isCancelled: Bool
    public var colourHex: String?
    public var textColourHex: String?

    public init(
        id: String? = nil,
        lineId: String,
        linePublicCode: String,
        transportMode: TransportMode,
        destination: String,
        quayId: String? = nil,
        quayPublicCode: String? = nil,
        aimedDepartureTime: Date,
        expectedDepartureTime: Date,
        isRealtime: Bool,
        isCancelled: Bool = false,
        colourHex: String? = nil,
        textColourHex: String? = nil
    ) {
        self.id = id ?? Departure.makeID(
            aimedDepartureTime: aimedDepartureTime,
            lineId: lineId,
            quayId: quayId,
            destination: destination
        )
        self.lineId = lineId
        self.linePublicCode = linePublicCode
        self.transportMode = transportMode
        self.destination = destination
        self.quayId = quayId
        self.quayPublicCode = quayPublicCode
        self.aimedDepartureTime = aimedDepartureTime
        self.expectedDepartureTime = expectedDepartureTime
        self.isRealtime = isRealtime
        self.isCancelled = isCancelled
        self.colourHex = colourHex
        self.textColourHex = textColourHex
    }

    public static func makeID(
        aimedDepartureTime: Date,
        lineId: String,
        quayId: String?,
        destination: String
    ) -> String {
        let epoch = Int(aimedDepartureTime.timeIntervalSince1970)
        return "\(epoch)|\(lineId)|\(quayId ?? "-")|\(destination)"
    }

    public var delayMinutes: Int {
        Int((expectedDepartureTime.timeIntervalSince(aimedDepartureTime) / 60.0).rounded())
    }

    public var isDelayed: Bool {
        delayMinutes >= 1
    }

    public var resolvedColourHex: String {
        if let colourHex, !colourHex.isEmpty {
            return colourHex
        }
        return transportMode.defaultColourHex
    }

    public var resolvedTextColourHex: String {
        if let textColourHex, !textColourHex.isEmpty {
            return textColourHex
        }
        return transportMode.defaultTextColourHex
    }

    public var platformLabel: String? {
        guard let quayPublicCode, !quayPublicCode.isEmpty else { return nil }
        return transportMode.platformLabel(for: quayPublicCode)
    }

    public func minutesUntil(from now: Date) -> Int {
        let seconds = expectedDepartureTime.timeIntervalSince(now)
        return Int(floor(seconds / 60.0))
    }

    public func formattedClockTime(timeZone: TimeZone = PendlConstants.osloTimeZone) -> String {
        DepartureFormatters.clockString(for: expectedDepartureTime, timeZone: timeZone)
    }

    public func formattedAimedClockTime(timeZone: TimeZone = PendlConstants.osloTimeZone) -> String {
        DepartureFormatters.clockString(for: aimedDepartureTime, timeZone: timeZone)
    }

    public func compactDisplay(from now: Date, timeZone: TimeZone = PendlConstants.osloTimeZone) -> String {
        if isCancelled {
            return formattedClockTime(timeZone: timeZone)
        }
        let minutes = minutesUntil(from: now)
        if minutes <= 0 {
            return "Nå"
        }
        if minutes <= 14 {
            return "\(minutes) min"
        }
        return formattedClockTime(timeZone: timeZone)
    }
}

public enum DepartureFormatters {
    private static let lock = NSLock()
    private static var cache: [String: DateFormatter] = [:]

    public static func clockString(for date: Date, timeZone: TimeZone) -> String {
        lock.lock()
        defer { lock.unlock() }
        let key = timeZone.identifier
        let formatter: DateFormatter
        if let existing = cache[key] {
            formatter = existing
        } else {
            let f = DateFormatter()
            f.locale = Locale(identifier: "nb_NO")
            f.timeZone = timeZone
            f.dateFormat = "HH:mm"
            cache[key] = f
            formatter = f
        }
        return formatter.string(from: date)
    }
}

public struct RouteDepartureSnapshot: Codable, Hashable, Sendable {
    public var routeId: UUID
    public var departures: [Departure]
    public var fetchedAt: Date
    public var errorMessage: String?

    public init(
        routeId: UUID,
        departures: [Departure],
        fetchedAt: Date,
        errorMessage: String? = nil
    ) {
        self.routeId = routeId
        self.departures = departures
        self.fetchedAt = fetchedAt
        self.errorMessage = errorMessage
    }

    public func upcomingDepartures(from now: Date, limit: Int) -> [Departure] {
        let cutoff = now.addingTimeInterval(-30)
        return departures
            .filter { $0.expectedDepartureTime >= cutoff }
            .sorted { $0.expectedDepartureTime < $1.expectedDepartureTime }
            .prefix(limit)
            .map { $0 }
    }
}

public struct DepartureCache: Codable, Hashable, Sendable {
    public var snapshots: [UUID: RouteDepartureSnapshot]
    public var lastUpdated: Date?

    public init(
        snapshots: [UUID: RouteDepartureSnapshot] = [:],
        lastUpdated: Date? = nil
    ) {
        self.snapshots = snapshots
        self.lastUpdated = lastUpdated
    }
}
