import PendlCore
import SwiftUI

struct WidgetLineBadge: View {
    let code: String
    let mode: TransportMode
    let backgroundHex: String
    let textHex: String
    var compact: Bool = true

    var body: some View {
        HStack(spacing: 3) {
            if !compact {
                Image(systemName: mode.symbolName)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(code)
                .font(.system(size: compact ? 11 : 12, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(Color(widgetHex: textHex) ?? .white)
        .padding(.horizontal, compact ? 6 : 7)
        .padding(.vertical, compact ? 2 : 3)
        .frame(minWidth: compact ? 30 : 38)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(widgetHex: backgroundHex) ?? .accentColor)
        )
    }
}

extension Color {
    init?(widgetHex: String) {
        let cleaned = widgetHex
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "#")))
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value & 0xFF0000) >> 16) / 255.0
        let g = Double((value & 0x00FF00) >> 8) / 255.0
        let b = Double(value & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
