import Foundation

public final class SharedStore: @unchecked Sendable {
    public static let shared = SharedStore()

    private let baseDirectory: URL
    private let lock = NSLock()
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public let isUsingAppGroup: Bool

    private static let configFilename = "configuration.json"
    private static let cacheFilename = "departures_cache.json"

    public init(baseDirectory: URL? = nil, appGroupIdentifier: String = PendlConstants.appGroupIdentifier) {
        if let baseDirectory {
            self.baseDirectory = baseDirectory
            self.isUsingAppGroup = false
        } else {
            #if os(iOS) || os(macOS)
            if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
                self.baseDirectory = container.appendingPathComponent("Pendl", isDirectory: true)
                self.isUsingAppGroup = true
            } else {
                let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                    ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                self.baseDirectory = appSupport.appendingPathComponent("Pendl", isDirectory: true)
                self.isUsingAppGroup = false
            }
            #else
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("Pendl", isDirectory: true)
            self.isUsingAppGroup = false
            #endif
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func loadConfiguration() -> PendlConfiguration {
        lock.lock()
        defer { lock.unlock() }
        let url = baseDirectory.appendingPathComponent(Self.configFilename)
        guard let data = try? Data(contentsOf: url),
              let config = try? decoder.decode(PendlConfiguration.self, from: data),
              !config.profiles.isEmpty else {
            return DefaultConfiguration.make()
        }
        return config
    }

    public func saveConfiguration(_ configuration: PendlConfiguration) {
        lock.lock()
        defer { lock.unlock() }
        write(configuration, to: Self.configFilename)
    }

    public func loadCache() -> DepartureCache {
        lock.lock()
        defer { lock.unlock() }
        let url = baseDirectory.appendingPathComponent(Self.cacheFilename)
        guard let data = try? Data(contentsOf: url),
              let cache = try? decoder.decode(DepartureCache.self, from: data) else {
            return DepartureCache()
        }
        return cache
    }

    public func saveCache(_ cache: DepartureCache) {
        lock.lock()
        defer { lock.unlock() }
        write(cache, to: Self.cacheFilename)
    }

    @discardableResult
    public func updateLocation(
        _ coordinate: GeoCoordinate,
        timestamp: Date = Date()
    ) -> (configuration: PendlConfiguration, resolved: ResolvedProfile?) {
        var config = loadConfiguration()
        config.lastKnownCoordinate = coordinate
        config.lastLocationUpdate = timestamp
        let resolved = ProfileResolver.resolve(configuration: config, currentCoordinate: coordinate)
        if let resolved, resolved.reason != .manualOverride {
            config.lastDetectedProfileId = resolved.profile.id
        }
        saveConfiguration(config)
        return (config, resolved)
    }

    @discardableResult
    public func setSelectionMode(_ mode: ProfileSelectionMode) -> PendlConfiguration {
        var config = loadConfiguration()
        config.selectionMode = mode
        saveConfiguration(config)
        return config
    }

    /// Cycles selection mode: Auto -> profile[0] -> profile[1] -> ... -> Auto
    @discardableResult
    public func cycleProfileSelection() -> PendlConfiguration {
        var config = loadConfiguration()
        guard !config.profiles.isEmpty else { return config }

        switch config.selectionMode {
        case .automatic:
            config.selectionMode = .manual(config.profiles[0].id)
        case .manual(let currentId):
            if let index = config.profiles.firstIndex(where: { $0.id == currentId }),
               index + 1 < config.profiles.count {
                config.selectionMode = .manual(config.profiles[index + 1].id)
            } else {
                config.selectionMode = .automatic
            }
        }
        saveConfiguration(config)
        return config
    }

    private func write<T: Encodable>(_ value: T, to filename: String) {
        do {
            try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
            let data = try encoder.encode(value)
            let target = baseDirectory.appendingPathComponent(filename)
            try data.write(to: target, options: .atomic)
        } catch {
            // Best-effort persistence inside widget/app sandbox.
        }
    }
}
