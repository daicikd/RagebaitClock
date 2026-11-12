//
//  CrazyTheme.swift
//  RagebaitClock
//
//  One place for every color used by the crazy-mode takeover and its missions.
//  Each color has a light AND a dark variant, so the wake-up screen stays
//  readable no matter which appearance the phone is in. Never hardcode
//  `.white` / `.black` in a mission — use these instead.
//

import SwiftUI
import UIKit

enum CrazyTheme {
    /// Full-screen background: warm off-white in light mode, red-tinted
    /// near-black in dark mode (easy on just-opened eyes, still alarming).
    static let background = dynamic(light: 0xFFF4F1, dark: 0x120808)

    /// Cards, keypad keys, number tiles.
    static let card = dynamic(light: 0xFFFFFF, dark: 0x2B1A1A)

    /// Main text on the background or on cards.
    static let text = dynamic(light: 0x1C0F0F, dark: 0xFFF1EE)

    /// Secondary / helper text.
    static let secondaryText = dynamic(light: 0x6B5555, dark: 0xC7AFAB)

    /// The big "WAKE UP!" title and error states.
    static let alarmRed = dynamic(light: 0xE0241B, dark: 0xFF5A4F)

    /// Success state (a correct tap, a finished round).
    static let success = dynamic(light: 0x1E9E4A, dark: 0x34C760)

    /// Solid pill buttons (the STOP decoys): dark pills in light mode, light
    /// pills in dark mode, so they always stand out from the background.
    static let pill = dynamic(light: 0x1C0F0F, dark: 0xFFF1EE)
    static let pillText = dynamic(light: 0xFFFFFF, dark: 0x1C0F0F)

    /// Builds a color that switches automatically with light / dark mode.
    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
