import SwiftUI
import WidgetKit

struct PendlWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PendlWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemLarge:
            LargeWidgetView(entry: entry)
        default:
            MediumWidgetView(entry: entry)
        }
    }
}
