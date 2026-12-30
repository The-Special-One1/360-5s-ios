import SwiftUI

/// Design tokens dark-cinema alinhados com a versão Android do 360/5s.
enum Tokens {
    static let bg = Color(hex: 0x0A0A0C)
    static let surface = Color(hex: 0x141418)
    static let surfaceRaised = Color(hex: 0x1E1E24)
    static let border = Color(hex: 0x2A2A32)

    static let textPrimary = Color(hex: 0xF5F5F7)
    static let textMuted = Color(hex: 0x9898A6)

    static let accent = Color(hex: 0xE8B968)      // Amber cinematográfico
    static let accentCyan = Color(hex: 0x5CC8D7)  // Anamórfico / telemetria
    static let success = Color(hex: 0x45C486)
    static let warning = Color(hex: 0xF2B84B)
    static let error = Color(hex: 0xE85D5D)
    static let scrim = Color.black.opacity(0.65)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
