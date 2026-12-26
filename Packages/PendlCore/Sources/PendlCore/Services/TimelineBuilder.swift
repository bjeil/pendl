import Foundation

public struct TimelineSchedule: Equatable, Sendable {
    public var entries: [Date]
    public var nextRefresh: Date

    public init(entries: [Date], nextRefresh: Date) {
        self.entries = entries
        self.nextRefresh = nextRefresh
    }
}

public enum TimelineBuilder {
    /// Generates WidgetKit timeline dates that keep relative countdowns (`"4 min"`) fresh
    /// and drop departed trips 15 seconds after departure.
    public static func entryDates(
        from snapshots: [RouteDepartureSnapshot],
        now: Date,
        horizonMinutes: Int = 25,
        maxEntries: Int = 12
    ) -> TimelineSchedule {
        let horizonEnd = now.addingTimeInterval(TimeInterval(horizonMinutes * 60))
        var candidates: [Date] = [now]

        // Periodic 5-minute ticks keep relative countdown labels accurate.
        var tick = now.addingTimeInterval(5 * 60)
        while tick <= horizonEnd {
            candidates.append(tick)
            tick = tick.addingTimeInterval(5 * 60)
        }

        // Schedule an entry 15 seconds after each upcoming departure within the horizon.
        var thirdDepartures: [Date] = []
        for snapshot in snapshots {
            let upcoming = snapshot.upcomingDepartures(from: now, limit: 6)
            for dep in upcoming {
                let after = dep.expectedDepartureTime.addingTimeInterval(15)
                if after > now && after <= horizonEnd {
                    candidates.append(after)
                }
            }
            if upcoming.count >= 3 {
                thirdDepartures.append(upcoming[2].expectedDepartureTime.addingTimeInterval(30))
            }
        }

        // Sort and deduplicate entries closer than 30 seconds to keep the timeline compact.
        let sorted = candidates.sorted()
        var deduped: [Date] = []
        for date in sorted {
            if let last = deduped.last, date.timeIntervalSince(last) < 30 {
                continue
            }
            deduped.append(date)
            if deduped.count >= maxEntries {
                break
            }
        }

        // Next API refresh: ~12 min default, or shortly after the earliest route's 3rd departure,
        // clamped to [5 min, 20 min] to respect WidgetKit budget & Entur rate limits.
        let minRefresh = now.addingTimeInterval(5 * 60)
        let defaultRefresh = now.addingTimeInterval(12 * 60)
        let maxRefresh = now.addingTimeInterval(20 * 60)
        let earliestThird = thirdDepartures.min() ?? defaultRefresh
        let nextRefresh = min(max(earliestThird, minRefresh), maxRefresh)

        return TimelineSchedule(entries: deduped, nextRefresh: nextRefresh)
    }
}
