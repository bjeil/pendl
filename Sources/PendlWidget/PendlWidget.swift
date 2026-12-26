import PendlCore
import SwiftUI
import WidgetKit

struct PendlWidget: Widget {
    let kind: String = PendlConstants.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PendlTimelineProvider()) { entry in
            PendlWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Pendl – Neste avganger")
        .description("Viser de 3 neste avgangene for din aktive pendlerprofil (Sandnes / Stavanger).")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
