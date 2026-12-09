import AppKit

/// Light or dark for every window, or follow the Mac.
enum Theme: String, CaseIterable, Identifiable {
    case system, light, dark

    static let key = "theme"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    @MainActor func apply() {
        NSApplication.shared.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    @MainActor static func applySaved() {
        (UserDefaults.standard.string(forKey: key).flatMap(Theme.init) ?? .system).apply()
    }
}
