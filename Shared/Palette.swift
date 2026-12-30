import SwiftUI

/// The whole palette. Black and white carry the page. Green is growing and the thing to do. Blue is water, rain and cold. Orange is sun, heat, ripe food and anything that needs a look.
enum Ink {
    static func pick(_ light: UInt32, _ dark: UInt32) -> Color {
        #if os(watchOS)
        return Color(hex: dark)
        #else
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
        #endif
    }
    static let page = pick(0xFFFFFF, 0x000000)
    static let soft = pick(0xF3F5F2, 0x161817)      // the one quiet surface
    static let raised = pick(0xFFFFFF, 0x1E2120)
    static let main = pick(0x0B0F0C, 0xF6F8F6)
    static let sub = pick(0x565E58, 0xA6AEA8)
    static let line = pick(0xE2E6E1, 0x2B2F2C)
    static let faint = pick(0xC9CFC9, 0x474D49)     // empty bars and ticks

    static let green = pick(0x16A34A, 0x35C964)     // marks
    static let greenFill = pick(0x137A38, 0x35C964) // buttons, with onGreen on top
    static let greenText = pick(0x117033, 0x4AD678)
    static let greenSoft = pick(0xDDF3E3, 0x12301D)
    static let onGreen = pick(0xFFFFFF, 0x04140A)
    static let blue = pick(0x0A7AFF, 0x3D9BFF)
    static let blueText = pick(0x0060D0, 0x6CB4FF)
    static let blueSoft = pick(0xDDECFF, 0x0E2744)
    static let orange = pick(0xFF8A00, 0xFF9F2E)
    static let orangeText = pick(0xB34A00, 0xFFB25C)
    static let orangeSoft = pick(0xFFECD6, 0x3A2408)
}
extension Color { init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) } }
