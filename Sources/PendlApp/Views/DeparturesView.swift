import PendlCore
import SwiftUI

struct DeparturesView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var bindableState = appState

        NavigationStack(path: $bindableState.navigationPath) {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        profilePickerBar

                        if let resolved = appState.resolvedProfile {
                            statusRow(resolved: resolved)

                            if let error = appState.errorMessage {
                                errorBanner(error)
                            }

                            if resolved.profile.routes.isEmpty {
                                ContentUnavailableView(
                                    "Ingen ruter i \(resolved.profile.name)",
                                    systemImage: "bus.fill",
                                    description: Text("Gå til Profiler-fanen for å legge til holdeplasser og linjer.")
                                )
                                .padding(.top, 32)
                            } else {
                                LazyVStack(spacing: 12) {
                                    ForEach(resolved.profile.routes) { route in
                                        NavigationLink(value: RouteNavigationTarget(profileId: resolved.profile.id, routeId: route.id)) {
                                            RouteCardView(
                                                route: route,
                                                snapshot: appState.snapshots[route.id],
                                                now: timeline.date,
                                                isFavorite: appState.configuration.smallWidgetRouteId == route.id
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        } else {
                            ContentUnavailableView(
                                "Ingen profiler",
                                systemImage: "map",
                                description: Text("Opprett en pendlerprofil i Profiler-fanen.")
                            )
                        }
                    }
                    .padding()
                }
                .refreshable {
                    await appState.refresh(force: true)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Pendl")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            await appState.refresh(force: true)
                        }
                    } label: {
                        if appState.isRefreshing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .accessibilityLabel("Oppdater avganger")
                }
            }
            .navigationDestination(for: RouteNavigationTarget.self) { target in
                if let match = appState.route(profileId: target.profileId, routeId: target.routeId) {
                    RouteDetailView(profile: match.profile, route: match.route)
                } else {
                    ContentUnavailableView("Rute ikke funnet", systemImage: "questionmark.circle")
                }
            }
        }
    }

    private var profilePickerBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                profileChip(
                    title: "Auto",
                    symbol: "location.fill",
                    isSelected: appState.configuration.selectionMode.isAutomatic
                ) {
                    appState.selectMode(.automatic)
                }

                ForEach(appState.configuration.profiles) { profile in
                    let isSelected = appState.configuration.selectionMode == .manual(profile.id)
                    profileChip(
                        title: profile.name,
                        symbol: profile.symbolName,
                        isSelected: isSelected
                    ) {
                        appState.selectMode(.manual(profile.id))
                    }
                }
            }
        }
    }

    private func profileChip(
        title: String,
        symbol: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
    }

    private func statusRow(resolved: ResolvedProfile) -> some View {
        HStack(spacing: 6) {
            Text(resolved.profile.name)
                .font(.headline)
            Text("· \(resolved.reason.localizedLabel)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let distance = resolved.formattedDistance {
                Text("(\(distance))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let updated = appState.lastUpdated {
                Text("Kl. \(DepartureFormatters.clockString(for: updated, timeZone: PendlConstants.osloTimeZone))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.orange.opacity(0.14))
        )
    }
}

private struct RouteCardView: View {
    let route: RouteWatch
    let snapshot: RouteDepartureSnapshot?
    let now: Date
    let isFavorite: Bool

    var body: some View {
        let upcoming = snapshot?.upcomingDepartures(from: now, limit: 4) ?? []

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AppLineBadge(
                    code: route.badgeText,
                    mode: route.transportMode,
                    backgroundHex: route.resolvedAccentHex,
                    textHex: route.resolvedTextHex
                )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(route.displayTitle)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(.yellow)
                        }
                    }

                    HStack(spacing: 4) {
                        if let quay = route.quayLabel {
                            Text(quay)
                        }
                        if let hint = route.directionHint, !hint.isEmpty {
                            Text(route.quayLabel != nil ? "· \(hint)" : hint)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            if upcoming.isEmpty {
                HStack {
                    Text(snapshot?.errorMessage ?? "Ingen kommende avganger funnet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(upcoming) { dep in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(dep.isCancelled ? Color.red : (dep.isRealtime ? Color.green : Color.secondary.opacity(0.4)))
                                    .frame(width: 6, height: 6)
                                Text(dep.isCancelled ? "Innst." : dep.compactDisplay(from: now))
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(dep.isCancelled ? Color.red : Color.primary)
                                    .lineLimit(1)
                            }
                            HStack(spacing: 3) {
                                Text(dep.formattedClockTime())
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .strikethrough(dep.isCancelled)
                                if dep.isDelayed && !dep.isCancelled {
                                    Text("+\(dep.delayMinutes)")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.orange)
                                } else if route.quayId == nil, let platform = dep.platformLabel {
                                    Text(platform)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(.tertiarySystemGroupedBackground))
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}
