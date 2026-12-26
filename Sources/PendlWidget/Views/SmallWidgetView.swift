import AppIntents
import PendlCore
import SwiftUI
import WidgetKit

struct SmallWidgetView: View {
    let entry: PendlWidgetEntry

    var body: some View {
        if let route = entry.smallWidgetRoute {
            let departures = entry.snapshots[route.id]?.upcomingDepartures(from: entry.date, limit: 3) ?? []

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    WidgetLineBadge(
                        code: route.badgeText,
                        mode: route.transportMode,
                        backgroundHex: route.resolvedAccentHex,
                        textHex: route.resolvedTextHex,
                        compact: true
                    )
                    Spacer(minLength: 2)
                    Button(intent: SwitchProfileIntent()) {
                        Image(systemName: entry.selectionMode.isAutomatic ? "location.fill" : "hand.tap.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(4)
                            .background(Circle().fill(.quaternary))
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(route.displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        Text(entry.resolvedProfile.profile.name)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        if let quayLabel = route.quayLabel {
                            Text("· \(quayLabel)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                }

                Spacer(minLength: 0)

                if departures.isEmpty {
                    Text("Ingen avganger")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(departures) { dep in
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(dep.isCancelled ? Color.red : (dep.isRealtime ? Color.green : Color.secondary.opacity(0.45)))
                                    .frame(width: 5, height: 5)
                                Text(dep.formattedClockTime())
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .strikethrough(dep.isCancelled)
                                Spacer(minLength: 2)
                                if dep.isDelayed && !dep.isCancelled {
                                    Text("+\(dep.delayMinutes)")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(.orange)
                                }
                                Text(dep.isCancelled ? "Innst." : dep.compactDisplay(from: entry.date))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(dep.isCancelled ? Color.red : Color.secondary)
                            }
                        }
                    }
                }
            }
            .widgetURL(DeepLink.routeURL(profileId: entry.resolvedProfile.profile.id, routeId: route.id))
        } else {
            VStack(spacing: 6) {
                Image(systemName: "tram.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text("Ingen ruter")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
