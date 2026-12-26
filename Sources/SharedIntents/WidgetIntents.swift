import AppIntents
import Foundation
import PendlCore
import WidgetKit

/// Interactive widget button intent to cycle or directly select a commute profile.
struct SwitchProfileIntent: AppIntent {
    static var title: LocalizedStringResource = "Bytt pendlerprofil"
    static var description: IntentDescription? = IntentDescription("Bytter mellom automatisk stedsvalg og lagrede pendlerprofiler (f.eks. Sandnes og Stavanger).")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Profil-ID")
    var profileId: String?

    init() {
        self.profileId = nil
    }

    init(profileId: String?) {
        self.profileId = profileId
    }

    func perform() async throws -> some IntentResult {
        let store = SharedStore.shared
        if let profileId {
            if profileId.lowercased() == "auto" {
                store.setSelectionMode(.automatic)
            } else if let uuid = UUID(uuidString: profileId) {
                store.setSelectionMode(.manual(uuid))
            } else {
                store.cycleProfileSelection()
            }
        } else {
            store.cycleProfileSelection()
        }

        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Interactive widget button intent to force-refresh departures from Entur.
struct RefreshDeparturesIntent: AppIntent {
    static var title: LocalizedStringResource = "Oppdater avganger"
    static var description: IntentDescription? = IntentDescription("Henter ferske avganger fra Entur for aktiv profil.")
    static var openAppWhenRun: Bool = false

    init() {}

    func perform() async throws -> some IntentResult {
        let store = SharedStore.shared
        let config = store.loadConfiguration()
        if let resolved = ProfileResolver.resolve(configuration: config) {
            let repo = DepartureRepository(store: store)
            _ = await repo.loadDepartures(
                for: resolved.profile.routes,
                count: 12,
                forceRefresh: true
            )
        }

        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
