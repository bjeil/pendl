import AppIntents
import PendlCore
import SwiftUI
import WidgetKit

struct MediumWidgetView: View {
    let entry: PendlWidgetEntry

    var body: some View {
        let profile = entry.resolvedProfile.profile
        let routes = Array(profile.routes.prefix(3))

        VStack(alignment: .leading, spacing: 8) {
            // Header with interactive profile switcher and refresh trigger
            HStack(spacing: 6) {
                Button(intent: SwitchProfileIntent()) {
                    HStack(spacing: 4) {
                        Image(systemName: entry.selectionMode.isAutomatic ? "location.fill" : "hand.tap.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(entry.selectionMode.isAutomatic ? Color.blue : Color.orange)
                        Text(profile.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.primary)
                        Text(entry.selectionMode.isAutomatic ? "Auto" : "Manuell")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.quaternary))
                }
                .buttonStyle(.plain)

                if entry.isStale {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                }

                Spacer(minLength: 4)

                if let lastUpdated = entry.lastUpdated {
                    Text(DepartureFormatters.clockString(for: lastUpdated, timeZone: PendlConstants.osloTimeZone))
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Button(intent: RefreshDeparturesIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(5)
                        .background(Circle().fill(.quaternary))
                }
                .buttonStyle(.plain)
            }

            if routes.isEmpty {
                Spacer()
                Text("Legg til ruter i Pendl-appen for \(profile.name).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                VStack(spacing: 6) {
                    ForEach(routes) { route in
                        Link(destination: DeepLink.routeURL(profileId: profile.id, routeId: route.id)) {
                            routeRow(route: route)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func routeRow(route: RouteWatch) -> some View {
        let departures = entry.snapshots[route.id]?.upcomingDepartures(from: entry.date, limit: 3) ?? []

        HStack(spacing: 6) {
            WidgetLineBadge(
                code: route.badgeText,
                mode: route.transportMode,
                backgroundHex: route.resolvedAccentHex,
                textHex: route.resolvedTextHex,
                compact: true
            )

            VStack(alignment: .leading, spacing: 1) {
                Text(route.displayTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle = routeSubtitle(route: route, firstDeparture: departures.first) {
                    Text(subtitle)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                if departures.isEmpty {
                    Text("—")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(departures) { dep in
                        departureChip(dep)
                    }
                }
            }
        }
    }

    private func routeSubtitle(route: RouteWatch, firstDeparture: Departure?) -> String? {
        var parts: [String] = []
        if let quay = route.quayLabel {
            parts.append(quay)
        } else if let livePlatform = firstDeparture?.platformLabel {
            parts.append(livePlatform)
        }
        if let hint = route.directionHint, !hint.isEmpty {
            parts.append(hint)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func departureChip(_ dep: Departure) -> some View {
        VStack(alignment: .center, spacing: 0) {
            Text(dep.isCancelled ? "Innst." : dep.compactDisplay(from: entry.date))
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(dep.isCancelled ? Color.red : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 2) {
                Circle()
                    .fill(dep.isCancelled ? Color.red : (dep.isRealtime ? Color.green : Color.secondary.opacity(0.4)))
                    .frame(width: 4, height: 4)
                if dep.isDelayed && !dep.isCancelled {
                    Text("+\(dep.delayMinutes)")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.orange)
                } else {
                    Text(dep.formattedClockTime())
                        .font(.system(size: 8.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(minWidth: 46)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.secondary.opacity(0.14))
        )
    }
}
