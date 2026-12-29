import SwiftUI

enum SoundSurfTheme {
    static let sand = Color(hex: 0xF6F2EA)
    static let oat = Color(hex: 0xE8DFCF)
    static let seafoam = Color(hex: 0xB7C9C2)
    static let ocean = Color(hex: 0x6D8FA1)
    static let deepBlue = Color(hex: 0x1F3340)
    static let driftwood = Color(hex: 0xB48B6A)
    static let green = Color(hex: 0x6F8F68)
    static let yellow = Color(hex: 0xD1A43A)
    static let orange = Color(hex: 0xC87843)
    static let red = Color(hex: 0xB8584F)
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: alpha
        )
    }
}

