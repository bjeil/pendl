import AppIntents
import PendlCore
import SwiftUI
import WidgetKit

struct LargeWidgetView: View {
    let entry: PendlWidgetEntry

    var body: some View {
        let profile = entry.resolvedProfile.profile
        let routes = Array(profile.routes.prefix(5))

        VStack(alignment: .leading, spacing: 10) {
            // Interactive profile selector strip
            HStack(spacing: 5) {
                profilePill(title: "Auto", icon: "location.fill", isSelected: entry.selectionMode.isAutomatic, profileId: "auto")
                ForEach(Array(entry.profiles.prefix(3))) { candidate in
                    let isSelected = entry.selectionMode == .manual(candidate.id)
                    profilePill(
                        title: candidate.name,
                        icon: nil,
                        isSelected: isSelected,
                        profileId: candidate.id.uuidString
                    )
                }
                Spacer(minLength: 2)
                Button(intent: RefreshDeparturesIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(6)
                        .background(Circle().fill(.quaternary))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                Text(profile.name)
                    .font(.system(size: 16, weight: .bold))
                Text("· \(entry.resolvedProfile.reason.localizedLabel)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                if let distance = entry.resolvedProfile.formattedDistance {
                    Text("(\(distance))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            if routes.isEmpty {
                Spacer()
                Text("Ingen ruter konfigurert i \(profile.name).")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                VStack(spacing: 8) {
                    ForEach(routes) { route in
                        Link(destination: DeepLink.routeURL(profileId: profile.id, routeId: route.id)) {
                            largeRouteCard(route: route)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            // Footer
            HStack {
                if entry.isStale {
                    Label("Viser sist lagrede tider", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                } else {
                    Label("Sanntid fra Entur (grønn prikk)", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let updated = entry.lastUpdated {
                    Text("Oppdatert \(DepartureFormatters.clockString(for: updated, timeZone: PendlConstants.osloTimeZone))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func profilePill(title: String, icon: String?, isSelected: Bool, profileId: String) -> some View {
        Button(intent: SwitchProfileIntent(profileId: profileId)) {
            HStack(spacing: 3) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 9, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(isSelected ? Color.blue : Color.secondary.opacity(0.18))
            )
        }
        .buttonStyle(.plain)
    }

    private func largeRouteCard(route: RouteWatch) -> some View {
        let departures = entry.snapshots[route.id]?.upcomingDepartures(from: entry.date, limit: 3) ?? []

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                WidgetLineBadge(
                    code: route.badgeText,
                    mode: route.transportMode,
                    backgroundHex: route.resolvedAccentHex,
                    textHex: route.resolvedTextHex,
                    compact: false
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(route.displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        if let quay = route.quayLabel {
                            Text(quay)
                        }
                        if let hint = route.directionHint, !hint.isEmpty {
                            Text(route.quayLabel != nil ? "· \(hint)" : hint)
                        }
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }

            if departures.isEmpty {
                Text("Ingen kommende avganger")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 6) {
                    ForEach(departures) { dep in
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(dep.isCancelled ? Color.red : (dep.isRealtime ? Color.green : Color.secondary.opacity(0.45)))
                                    .frame(width: 5, height: 5)
                                Text(dep.isCancelled ? "Innstilt" : dep.compactDisplay(from: entry.date))
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(dep.isCancelled ? Color.red : Color.primary)
                                    .lineLimit(1)
                            }
                            HStack(spacing: 3) {
                                Text(dep.formattedClockTime())
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .strikethrough(dep.isCancelled)
                                if dep.isDelayed && !dep.isCancelled {
                                    Text("+\(dep.delayMinutes)")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(.orange)
                                } else if route.quayId == nil, let platform = dep.platformLabel {
                                    Text(platform)
                                        .font(.system(size: 9, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.secondary.opacity(0.14))
                        )
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.secondary.opacity(0.08))
        )
    }
}
