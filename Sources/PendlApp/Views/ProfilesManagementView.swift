import PendlCore
import SwiftUI

struct ProfilesManagementView: View {
    @Environment(AppState.self) private var appState
    @State private var showingNewProfile = false
    @State private var showingResetConfirm = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(appState.configuration.profiles) { profile in
                        NavigationLink {
                            ProfileEditorView(profileId: profile.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: profile.symbolName)
                                    .font(.headline)
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(profile.name)
                                            .font(.headline)
                                        if appState.activeProfile?.id == profile.id {
                                            Text("Aktiv")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(Color.accentColor))
                                        }
                                    }

                                    HStack(spacing: 6) {
                                        Text("\(profile.routes.count) ruter")
                                        if let loc = profile.location {
                                            Text("· radius \(Int(loc.radiusMeters)) m")
                                        } else {
                                            Text("· ingen posisjon")
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .onDelete(perform: deleteProfiles)
                } header: {
                    Text("Pendlerprofiler")
                } footer: {
                    Text("Widgeten bytter automatisk mellom profiler basert på posisjon og radius. Du kan også overstyre manuelt direkte i widgeten.")
                }

                Section {
                    Button {
                        showingNewProfile = true
                    } label: {
                        Label("Ny profil", systemImage: "plus.circle.fill")
                    }

                    Button(role: .destructive) {
                        showingResetConfirm = true
                    } label: {
                        Label("Tilbakestill til Sandnes / Stavanger", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle("Profiler")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showingNewProfile) {
                NewProfileSheet()
            }
            .confirmationDialog(
                "Tilbakestille alle profiler?",
                isPresented: $showingResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Tilbakestill", role: .destructive) {
                    appState.resetToDefaults()
                }
                Button("Avbryt", role: .cancel) {}
            } message: {
                Text("Standardoppsettet for Sandnes og Stavanger gjenopprettes. Egendefinerte profiler og ruter fjernes.")
            }
        }
    }

    private func deleteProfiles(at offsets: IndexSet) {
        let targets = offsets.compactMap { index -> UUID? in
            guard index < appState.configuration.profiles.count else { return nil }
            return appState.configuration.profiles[index].id
        }
        for id in targets {
            appState.deleteProfile(id: id)
        }
    }
}

private struct NewProfileSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var symbolName = "mappin.circle.fill"
    @State private var radiusMeters: Double = 3_000
    @State private var useCurrentLocation = true

    private let symbols = ["house.fill", "building.2.fill", "briefcase.fill", "mappin.circle.fill", "tram.fill", "figure.walk"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Navn") {
                    TextField("F.eks. Forus eller Hjemme", text: $name)
                }

                Section("Ikon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(symbols, id: \.self) { symbol in
                            Button {
                                symbolName = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(symbolName == symbol ? Color.white : Color.primary)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(symbolName == symbol ? Color.accentColor : Color.secondary.opacity(0.15))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Stedsområde") {
                    Toggle("Bruk nåværende posisjon", isOn: $useCurrentLocation)
                    VStack(alignment: .leading) {
                        Text("Radius: \(Int(radiusMeters)) m")
                            .font(.subheadline)
                        Slider(value: $radiusMeters, in: 500...15_000, step: 250)
                    }
                }
            }
            .navigationTitle("Ny profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Opprett") {
                        let coord = useCurrentLocation ? appState.locationService.lastCoordinate : nil
                        let location = coord.map { ProfileLocation(coordinate: $0, radiusMeters: radiusMeters) }
                        let profile = CommuteProfile(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            symbolName: symbolName,
                            location: location,
                            routes: []
                        )
                        appState.saveProfile(profile)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
