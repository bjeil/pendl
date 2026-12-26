import PendlCore
import SwiftUI

struct RouteDetailView: View {
    @Environment(AppState.self) private var appState
    let profile: CommuteProfile
    let route: RouteWatch

    @State private var snapshot: RouteDepartureSnapshot?
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let upcoming = (snapshot ?? appState.snapshots[route.id])?
                .upcomingDepartures(from: timeline.date, limit: 25) ?? []

            List {
                Section {
                    HStack(spacing: 12) {
                        AppLineBadge(
                            code: route.badgeText,
                            mode: route.transportMode,
                            backgroundHex: route.resolvedAccentHex,
                            textHex: route.resolvedTextHex,
                            large: true
                        )

                        VStack(alignment: .leading, spacing: 3) {
                            Text(route.stopName)
                                .font(.headline)
                            HStack(spacing: 6) {
                                Text(profile.name)
                                if let quay = route.quayLabel {
                                    Text("· \(quay)")
                                }
                                if let hint = route.directionHint, !hint.isEmpty {
                                    Text("· mot \(hint)")
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    HStack(spacing: 16) {
                        Label("Sanntid", systemImage: "circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.green)
                        Label("Rutetabell", systemImage: "circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary.opacity(0.6))
                        Label("Forsinket", systemImage: "clock.badge.exclamationmark")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Section("Kommende avganger (\(upcoming.count))") {
                    if isLoading && upcoming.isEmpty {
                        HStack {
                            ProgressView()
                            Text("Henter avganger fra Entur...")
                                .foregroundStyle(.secondary)
                        }
                    } else if upcoming.isEmpty {
                        Text("Ingen avganger de neste 24 timene.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(upcoming) { dep in
                            departureRow(dep, now: timeline.date)
                        }
                    }
                }
            }
            .refreshable {
                await loadDetailed()
            }
        }
        .navigationTitle(route.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    appState.setSmallWidgetFavorite(route.id)
                } label: {
                    let isFav = appState.configuration.smallWidgetRouteId == route.id
                    Image(systemName: isFav ? "star.fill" : "star")
                        .foregroundStyle(isFav ? Color.yellow : Color.secondary)
                }
                .accessibilityLabel("Bruk i liten widget")
            }
        }
        .task(id: route.id) {
            await loadDetailed()
        }
    }

    private func departureRow(_ dep: Departure, now: Date) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(dep.isCancelled ? Color.red : (dep.isRealtime ? Color.green : Color.secondary.opacity(0.45)))
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(dep.linePublicCode)
                        .font(.subheadline.weight(.bold))
                    Text(dep.destination.isEmpty ? route.displayTitle : dep.destination)
                        .font(.subheadline)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    if let platform = dep.platformLabel {
                        Text(platform)
                    }
                    Text(dep.isRealtime ? "Sanntid" : "Planlagt")
                    if dep.isDelayed && !dep.isCancelled {
                        Text("Oppr. \(dep.formattedAimedClockTime())")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                if dep.isCancelled {
                    Text("Innstilt")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.red)
                    Text(dep.formattedAimedClockTime())
                        .font(.caption.monospacedDigit())
                        .strikethrough()
                        .foregroundStyle(.secondary)
                } else {
                    Text(dep.compactDisplay(from: now))
                        .font(.headline.monospacedDigit())
                    HStack(spacing: 4) {
                        if dep.isDelayed {
                            Text("+\(dep.delayMinutes) min")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.orange)
                        }
                        Text(dep.formattedClockTime())
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func loadDetailed() async {
        isLoading = true
        errorMessage = nil
        do {
            let fetched = try await appState.repository.fetchDetailedDepartures(for: route, count: 25)
            snapshot = fetched
            appState.snapshots[route.id] = fetched
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
