import PendlCore
import SwiftUI

struct AddRouteView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let profileId: UUID

    @State private var searchText = ""
    @State private var searchResults: [StopSearchResult] = []
    @State private var isSearching = false
    @State private var selectedStop: StopSearchResult?
    @State private var metadata: StopPlaceMetadata?
    @State private var isLoadingMetadata = false
    @State private var selectedQuayId: String = ""
    @State private var selectedLineId: String = ""
    @State private var customTitle: String = ""
    @State private var directionHint: String = ""
    @State private var errorMessage: String?

    private var availableLines: [LineMetadata] {
        guard let metadata else { return [] }
        if !selectedQuayId.isEmpty,
           let quay = metadata.quays.first(where: { $0.id == selectedQuayId }) {
            return quay.lines
        }
        return metadata.allLines
    }

    var body: some View {
        NavigationStack {
            Form {
                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                if let selectedStop {
                    Section("Valgt holdeplass") {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(selectedStop.name)
                                    .font(.headline)
                                if !selectedStop.subtitle.isEmpty {
                                    Text(selectedStop.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button("Endre") {
                                self.selectedStop = nil
                                self.metadata = nil
                                self.selectedQuayId = ""
                                self.selectedLineId = ""
                            }
                            .font(.subheadline)
                        }
                    }

                    if isLoadingMetadata {
                        Section {
                            HStack {
                                ProgressView()
                                Text("Henter spor og linjer fra Entur...")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else if let metadata {
                        Section("Spor / plattform") {
                            Picker("Plattform", selection: $selectedQuayId) {
                                Text("Alle spor / plattformer").tag("")
                                ForEach(metadata.quays) { quay in
                                    Text(quay.displayLabel()).tag(quay.id)
                                }
                            }
                            .onChange(of: selectedQuayId) { _, _ in
                                if !selectedLineId.isEmpty && !availableLines.contains(where: { $0.id == selectedLineId }) {
                                    selectedLineId = ""
                                }
                            }
                        }

                        Section("Linje") {
                            Picker("Linje", selection: $selectedLineId) {
                                Text("Alle linjer").tag("")
                                ForEach(availableLines) { line in
                                    Text("\(line.publicCode) · \(line.transportMode.localizedLabel)")
                                        .tag(line.id)
                                }
                            }
                        }

                        Section("Visningsnavn (valgfritt)") {
                            TextField(selectedStop.name, text: $customTitle)
                            TextField("Retningstips (f.eks. Stavanger)", text: $directionHint)
                        }
                    }
                } else {
                    Section("Søk i Entur") {
                        TextField("Skriv navn på holdeplass eller stasjon", text: $searchText)
                            .autocorrectionDisabled()
                    }

                    Section("Treff") {
                        if isSearching {
                            HStack {
                                ProgressView()
                                Text("Søker...")
                                    .foregroundStyle(.secondary)
                            }
                        } else if searchResults.isEmpty {
                            Text(searchText.count < 2 ? "Skriv minst 2 tegn for å søke." : "Ingen holdeplasser funnet.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(searchResults) { stop in
                                Button {
                                    selectStop(stop)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(stop.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                        if !stop.subtitle.isEmpty {
                                            Text(stop.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Legg til rute")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lagre") {
                        saveRoute()
                    }
                    .disabled(selectedStop == nil)
                }
            }
            .task(id: searchText) {
                guard selectedStop == nil else { return }
                let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.count >= 2 else {
                    searchResults = []
                    return
                }
                do {
                    try await Task.sleep(for: .milliseconds(350))
                    isSearching = true
                    errorMessage = nil
                    let clientName = appState.configuration.effectiveClientName
                    searchResults = try await appState.enturClient.searchStops(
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

    private func selectStop(_ stop: StopSearchResult) {
        selectedStop = stop
        selectedQuayId = ""
        selectedLineId = ""
        isLoadingMetadata = true
        errorMessage = nil

        Task {
            do {
                let clientName = appState.configuration.effectiveClientName
                metadata = try await appState.enturClient.fetchStopPlaceMetadata(
                    stopPlaceId: stop.id,
                    clientName: clientName
                )
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoadingMetadata = false
        }
    }

    private func saveRoute() {
        guard let selectedStop else { return }
        let selectedQuay = metadata?.quays.first(where: { $0.id == selectedQuayId })
        let selectedLine = availableLines.first(where: { $0.id == selectedLineId })
        let inferredMode = selectedLine?.transportMode ?? selectedQuay?.lines.first?.transportMode ?? .unknown

        let trimmedTitle = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHint = directionHint.trimmingCharacters(in: .whitespacesAndNewlines)

        let route = RouteWatch(
            stopPlaceId: selectedStop.id,
            stopName: metadata?.name ?? selectedStop.name,
            quayId: selectedQuay?.id,
            quayPublicCode: selectedQuay?.publicCode,
            lineId: selectedLine?.id,
            linePublicCode: selectedLine?.publicCode,
            transportMode: inferredMode,
            customTitle: trimmedTitle.isEmpty ? nil : trimmedTitle,
            directionHint: trimmedHint.isEmpty ? nil : trimmedHint,
            accentHex: selectedLine?.colourHex,
            textHex: selectedLine?.textColourHex
        )

        appState.addRoute(route, to: profileId)
        dismiss()
    }
}
