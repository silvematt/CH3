import SwiftUI

/// The design tokens from CLAUDE.md, in one place so every screen matches.
enum Theme {
    static let background = Color(hex: 0x121212)
    static let nowPlayingBackground = Color.black
    static let card = Color(hex: 0x242424)
    static let primaryText = Color.white
    static let secondaryText = Color(hex: 0xB3B3B3)
    static let buffered = Color(hex: 0x9A9A9A)
    /// Orange is reserved for the learning-goal parts: quality badge, buffer label, Lab.
    static let accent = Color(hex: 0xFFA24C)
    /// The scrubber's empty track. Not in the brief's table: dim enough that the
    /// grey "buffered" layer stays clearly visible on top of it.
    static let notLoaded = Color.white.opacity(0.2)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension Double {
    /// 149 → "2:29"
    var minuteSecond: String {
        Duration.seconds(self).formatted(.time(pattern: .minuteSecond))
    }
}
