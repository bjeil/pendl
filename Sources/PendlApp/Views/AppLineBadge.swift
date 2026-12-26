import PendlCore
import SwiftUI

struct AppLineBadge: View {
    let code: String
    let mode: TransportMode
    let backgroundHex: String
    let textHex: String
    var large: Bool = false

    var body: some View {
        HStack(spacing: large ? 5 : 4) {
            Image(systemName: mode.symbolName)
                .font(.system(size: large ? 13 : 11, weight: .bold))
            Text(code)
                .font(.system(size: large ? 15 : 13, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color(appHex: textHex) ?? .white)
        .padding(.horizontal, large ? 10 : 8)
        .padding(.vertical, large ? 5 : 3)
        .frame(minWidth: large ? 54 : 46)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(appHex: backgroundHex) ?? .accentColor)
        )
    }
}

extension Color {
    init?(appHex: String) {
        let cleaned = appHex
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
