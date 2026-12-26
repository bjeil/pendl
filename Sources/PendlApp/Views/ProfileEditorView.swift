import PendlCore
import SwiftUI

struct ProfileEditorView: View {
    @Environment(AppState.self) private var appState
    let profileId: UUID

    @State private var showingAddRoute = false
    @State private var showingLocationSearch = false
    @State private var name: String = ""
    @State private var radiusMeters: Double = 4_000

    private var profile: CommuteProfile? {
        appState.profile(for: profileId)
    }

    var body: some View {
        Group {
            if let profile {
                Form {
                    Section("Generelt") {
                        TextField("Profilnavn", text: $name)
                            .onSubmit { saveNameAndRadius() }
                        Button("Lagre navn") {
                            saveNameAndRadius()
                        }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name == profile.name)
                    }

                    Section("Stedsregel (geofence)") {
                        if let loc = profile.location {
                            HStack {
                                Text("Senterpunkt")
                                Spacer()
                                Text(String(format: "%.4f, %.4f", loc.coordinate.latitude, loc.coordinate.longitude))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Radius: \(Int(radiusMeters)) m")
                                    .font(.subheadline)
                                Slider(value: $radiusMeters, in: 500...15_000, step: 250) { editing in
                                    if !editing {
                                        saveNameAndRadius()
                                    }
                                }
                            }
                        } else {
                            Text("Ingen koordinater satt. Profilen velges kun manuelt eller hvis andre profiler mangler posisjon.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Button {
                            if let current = appState.locationService.lastCoordinate {
                                var updated = profile
                                updated.location = ProfileLocation(coordinate: current, radiusMeters: radiusMeters)
                                appState.saveProfile(updated)
                            } else {
                                appState.locationService.requestSingleLocationUpdate()
                            }
                        } label: {
                            Label("Sett til nåværende GPS-posisjon", systemImage: "location.fill")
                        }

                        Button {
                            showingLocationSearch = true
                        } label: {
                            Label("Velg senter fra Entur-holdeplass", systemImage: "magnifyingglass")
                        }

                        if profile.location != nil {
                            Button(role: .destructive) {
                                var updated = profile
                                updated.location = nil
                                appState.saveProfile(updated)
                            } label: {
                                Label("Fjern stedsregel", systemImage: "location.slash")
                            }
                        }
                    }

                    Section {
                        if profile.routes.isEmpty {
                            Text("Ingen ruter lagt til ennå.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(profile.routes) { route in
                                HStack(spacing: 10) {
                                    AppLineBadge(
                                        code: route.badgeText,
                                        mode: route.transportMode,
                                        backgroundHex: route.resolvedAccentHex,
                                        textHex: route.resolvedTextHex
                                    )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(route.displayTitle)
                                            .font(.subheadline.weight(.semibold))
                                        HStack(spacing: 4) {
                                            if let quay = route.quayLabel {
                                                Text(quay)
                                            } else {
                                                Text("Alle spor")
                                            }
                                            if let hint = route.directionHint, !hint.isEmpty {
                                                Text("· \(hint)")
                                            }
                                        }
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    }

                                    Spacer()

                                    Button {
                                        appState.setSmallWidgetFavorite(route.id)
                                    } label: {
                                        let isFav = appState.configuration.smallWidgetRouteId == route.id
                                        Image(systemName: isFav ? "star.fill" : "star")
                                            .foregroundStyle(isFav ? Color.yellow : Color.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Favoritt i liten widget")
                                }
                            }
                            .onDelete { offsets in
                                let ids = offsets.compactMap { index -> UUID? in
                                    guard index < profile.routes.count else { return nil }
                                    return profile.routes[index].id
                                }
                                for id in ids {
                                    appState.deleteRoute(id: id, from: profileId)
                                }
                            }
                            .onMove { source, destination in
                                appState.moveRoutes(in: profileId, from: source, to: destination)
                            }
                        }

                        Button {
                            showingAddRoute = true
                        } label: {
                            Label("Legg til rute / holdeplass", systemImage: "plus.circle.fill")
                        }
                    } header: {
                        Text("Ruter i profilen")
                    } footer: {
                        Text("Stjernemerket rute vises i den lille widgeten. De 3 øverste rutene vises i medium widget.")
                    }
                }
                .navigationTitle(profile.name)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        EditButton()
                    }
                }
                .onAppear {
                    name = profile.name
                    radiusMeters = profile.location?.radiusMeters ?? 4_000
                }
                .sheet(isPresented: $showingAddRoute) {
                    AddRouteView(profileId: profileId)
                }
                .sheet(isPresented: $showingLocationSearch) {
                    StopCoordinatePickerSheet { coordinate in
                        if var updated = appState.profile(for: profileId) {
                            updated.location = ProfileLocation(coordinate: coordinate, radiusMeters: radiusMeters)
                            appState.saveProfile(updated)
                        }
                    }
                }
            } else {
                ContentUnavailableView("Profil ikke funnet", systemImage: "questionmark.circle")
            }
        }
    }

    private func saveNameAndRadius() {
        guard var updated = appState.profile(for: profileId) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            updated.name = trimmed
        }
        if var loc = updated.location {
            loc.radiusMeters = radiusMeters
            updated.location = loc
        }
        appState.saveProfile(updated)
    }
}

private struct StopCoordinatePickerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let onSelect: (GeoCoordinate) -> Void

    @State private var query = ""
    @State private var results: [StopSearchResult] = []
    @State private var isSearching = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if isSearching {
                    HStack {
                        ProgressView()
                        Text("Søker i Entur...")
                            .foregroundStyle(.secondary)
                    }
                } else if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else if results.isEmpty && !query.isEmpty {
                    Text("Ingen treff.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(results) { result in
                        Button {
                            if let coord = result.coordinate {
                                onSelect(coord)
                                dismiss()
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.name)
                                    .foregroundStyle(.primary)
                                Text(result.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .disabled(result.coordinate == nil)
                    }
                }
            }
            .searchable(text: $query, prompt: "Søk etter holdeplass / stasjon")
            .navigationTitle("Velg senterpunkt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
            }
            .task(id: query) {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.count >= 2 else {
                    results = []
                    return
                }
                do {
                    try await Task.sleep(for: .milliseconds(350))
                    isSearching = true
                    errorMessage = nil
                    let clientName = appState.configuration.effectiveClientName
                    results = try await appState.enturClient.searchStops(
                        query: trimmed,
                        focus: appState.locationService.lastCoordinate,
                        clientName: clientName
                    )
                } catch is CancellationError {
                    return
                } catch let urlError as URLError where urlError.code == .cancelled {
                    return
                } catch {
                    errorMessage = error.localizedDescription
                }
                isSearching = false
            }
        }
    }
}
