import XCTest
@testable import PendlCore

final class SharedStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PendlCoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testConfigurationAndCacheRoundTrip() {
        let store = SharedStore(baseDirectory: tempDir)
        var config = store.loadConfiguration()
        XCTAssertEqual(config.profiles.count, 2)

        config.clientName = "test-client"
        store.saveConfiguration(config)

        let reloaded = store.loadConfiguration()
        XCTAssertEqual(reloaded.clientName, "test-client")

        let now = Date(timeIntervalSince1970: 1_766_768_400)
        let samples = DefaultConfiguration.sampleSnapshots(now: now)
        store.saveCache(DepartureCache(snapshots: samples, lastUpdated: now))

        let reloadedCache = store.loadCache()
        XCTAssertEqual(reloadedCache.snapshots.count, samples.count)
        XCTAssertEqual(reloadedCache.lastUpdated, now)
    }

    func testCycleProfileSelectionLoopsAutoSandnesStavangerAuto() {
        let store = SharedStore(baseDirectory: tempDir)
        let defaults = DefaultConfiguration.make()
        store.saveConfiguration(defaults)

        let c1 = store.cycleProfileSelection()
        XCTAssertEqual(c1.selectionMode, .manual(DefaultConfiguration.sandnesProfileId))

        let c2 = store.cycleProfileSelection()
        XCTAssertEqual(c2.selectionMode, .manual(DefaultConfiguration.stavangerProfileId))

        let c3 = store.cycleProfileSelection()
        XCTAssertEqual(c3.selectionMode, .automatic)
    }
}
