// Color(hex:) is adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import SwiftUI

extension Color {
    /// Creates a colour from "#RRGGBB"; anything else gives a neutral grey.
    init(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        var value: UInt64 = 0
        guard text.count == 6, Scanner(string: text).scanHexInt64(&value) else {
            self.init(.sRGB, red: 0.55, green: 0.55, blue: 0.6, opacity: 1)
            return
        }
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum Palette {
    static let railBackground = dynamic(dark: (0x1A, 0x1A, 0x1C), light: (0xF0, 0xF0, 0xF2))
    /// Search field and add bar surfaces.
    static let raised = dynamic(dark: (0x2C, 0x2C, 0x2E), light: (0xF2, 0xF2, 0xF5))

    /// ProtocolBadge colours.
    static func protocolFill(_ proto: DNSProtocol) -> Color {
        switch proto {
        case .udp: dynamic(dark: (0x2A, 0x34, 0x44), light: (0xE4, 0xEB, 0xF5))
        case .dot: dynamic(dark: (0x27, 0x3A, 0x30), light: (0xE3, 0xF0, 0xE7))
        case .doh: dynamic(dark: (0x34, 0x2C, 0x44), light: (0xED, 0xE7, 0xF6))
        }
    }

    static func protocolText(_ proto: DNSProtocol) -> Color {
        switch proto {
        case .udp: dynamic(dark: (0xA9, 0xBF, 0xDF), light: (0x3D, 0x55, 0x77))
        case .dot: dynamic(dark: (0xA6, 0xD1, 0xB4), light: (0x3B, 0x6A, 0x4B))
        case .doh: dynamic(dark: (0xC6, 0xB4, 0xE3), light: (0x5D, 0x4A, 0x85))
        }
    }

    private static func dynamic(dark: (Int, Int, Int), light: (Int, Int, Int)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let (r, g, b) = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
        })
    }
}
