import PendlCore
import SwiftUI

@main
struct PendlApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var appState = AppState()

    init() {
        BackgroundRefreshService.register()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                appState.onBecomeActive()
            case .background:
                BackgroundRefreshService.scheduleNextRefresh()
            default:
                break
            }
        }
    }
}
