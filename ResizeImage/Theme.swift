import SwiftUI

enum Theme {
    static let windowBackground = Color(hex: 0xF6F7F9)
    static let cardSurface = Color.white
    static let canvasMat = Color(hex: 0x22252A)
    static let systemBlue = Color(hex: 0x007AFF)
    static let blueTint = Color(hex: 0xEAF3FF)
    static let hairline = Color(hex: 0xE3E6EC)
    static let textPrimary = Color(hex: 0x1C1E21)
    static let textSecondary = Color(hex: 0x5C6370)
    static let textTertiary = Color(hex: 0x8B929E)
    static let success = Color(hex: 0x28A745)
    static let pillBackground = Color(hex: 0x1C1E21).opacity(0.82)
    static let overlayDim = Color.black.opacity(0.48)

    static let toolbarHeight: CGFloat = 52
    static let inspectorWidth: CGFloat = 320
    static let sidebarDefaultWidth: CGFloat = 220
    static let sidebarMinWidth: CGFloat = 180
    static let sidebarMaxWidth: CGFloat = 320
    static let windowCorner: CGFloat = 16
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension Font {
    static func studio(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.cardSurface)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
