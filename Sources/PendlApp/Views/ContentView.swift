import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var bindableState = appState

        TabView(selection: $bindableState.activeTab) {
            DeparturesView()
                .tabItem {
                    Label("Avganger", systemImage: "tram.fill")
                }
                .tag(AppTab.departures)

            ProfilesManagementView()
                .tabItem {
                    Label("Profiler", systemImage: "map.fill")
                }
                .tag(AppTab.profiles)

            SettingsView()
                .tabItem {
                    Label("Innstillinger", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
    }
}
