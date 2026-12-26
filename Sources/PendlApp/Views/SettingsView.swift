import PendlCore
import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var clientNameDraft: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Posisjon og automatisk stedsbytte") {
                    LabeledContent("Tilgang") {
                        Text(appState.locationService.authorizationLabel)
                            .foregroundStyle(.secondary)
                    }

                    if appState.locationService.authorizationStatus == .notDetermined {
                        Button("Gi posisjonstilgang ved bruk") {
                            appState.locationService.requestWhenInUseAuthorization()
                        }
                    } else if appState.locationService.authorizationStatus == .authorizedWhenInUse {
                        Button("Aktiver alltid-tilgang (bakgrunnsbytte)") {
                            appState.locationService.requestAlwaysAuthorization()
                        }
                    }

                    if appState.locationService.isAuthorized {
                        Button("Hent ny posisjon nå") {
                            appState.locationService.requestSingleLocationUpdate()
                        }
                    }

                    Button("Åpne iOS-innstillinger") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }

                    if let coord = appState.locationService.lastCoordinate {
                        LabeledContent("Sist kjent posisjon") {
                            Text(String(format: "%.4f, %.4f", coord.latitude, coord.longitude))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let error = appState.locationService.lastError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                if let coord = appState.locationService.lastCoordinate {
                    let distances = ProfileResolver.distancesToProfiles(
                        from: coord,
                        profiles: appState.configuration.profiles
                    )
                    if !distances.isEmpty {
                        Section {
                            ForEach(distances, id: \.profile.id) { entry in
                                LabeledContent(entry.profile.name) {
                                    Text(formatMeters(entry.distance))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } header: {
                            Text("Avstand til profiler")
                        } footer: {
                            Text("I grenseområdet (f.eks. Forus) brukes en buffer på \(Int(PendlConstants.forusHysteresisMeters)) m for å unngå rask vingling mellom profiler.")
                        }
                    }
                }

                Section {
                    TextField("ET-Client-Name", text: $clientNameDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit {
                            appState.updateClientName(clientNameDraft)
                        }
                    Button("Lagre klientnavn") {
                        appState.updateClientName(clientNameDraft)
                    }
                    .disabled(clientNameDraft == appState.configuration.clientName)
                } header: {
                    Text("Entur API")
                } footer: {
                    Text("Entur krever en unik ET-Client-Name-header (f.eks. bjeil-pendl-ios). Ingen hemmelig API-nøkkel trengs for Journey Planner v3.")
                }

                Section("Widget og lagring") {
                    LabeledContent("Delt lagring (App Group)") {
                        Text(appState.store.isUsingAppGroup ? "Aktiv" : "Lokal fallback")
                            .foregroundStyle(appState.store.isUsingAppGroup ? .green : .orange)
                    }

                    LabeledContent("Container-ID") {
                        Text(PendlConstants.appGroupIdentifier)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        Task {
                            await appState.refresh(force: true)
                        }
                    } label: {
                        Label("Oppdater widget nå", systemImage: "arrow.clockwise")
                    }
                }
            }
            .navigationTitle("Innstillinger")
            .onAppear {
                clientNameDraft = appState.configuration.clientName
            }
        }
    }

    private func formatMeters(_ meters: Double) -> String {
        if meters < 1000 {
            return "\(Int(meters.rounded())) m"
        }
        return String(format: "%.1f km", meters / 1000.0).replacingOccurrences(of: ".", with: ",")
    }
}
