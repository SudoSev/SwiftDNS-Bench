import SwiftUI

enum TextSize: Int, CaseIterable, Sendable {
    case small, medium, standard, large, extraLarge

    var title: String {
        switch self {
        case .small: "Small"
        case .medium: "Medium"
        case .standard: "Default"
        case .large: "Large"
        case .extraLarge: "Extra Large"
        }
    }

    var scale: CGFloat {
        switch self {
        case .small: 0.87
        case .medium: 0.93
        case .standard: 1.0
        case .large: 1.13
        case .extraLarge: 1.27
        }
    }

    var bigger: TextSize { TextSize(rawValue: rawValue + 1) ?? self }
    var smaller: TextSize { TextSize(rawValue: rawValue - 1) ?? self }

    var controlSize: ControlSize {
        switch self {
        case .small, .medium: .regular
        case .standard, .large: .large
        case .extraLarge: .extraLarge
        }
    }
}

enum AppFont {
    case display, pageTitle, title, lede, headline, body, secondary, mono

    /// Point size at Default text size.
    var baseSize: CGFloat {
        switch self {
        case .display: 32
        case .pageTitle: 28
        case .title: 22
        case .lede: 17
        case .headline, .body, .mono: 15
        case .secondary: 13
        }
    }

    var weight: Font.Weight {
        switch self {
        case .display, .pageTitle: .bold
        case .title: .semibold
        case .headline: .semibold
        default: .regular
        }
    }

    var design: Font.Design { self == .mono ? .monospaced : .default }
}

// Manual key: the @Entry macro plugin is not available to command-line `swift build`.
private struct TextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var textScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}

private struct AppFontModifier: ViewModifier {
    let style: AppFont
    @Environment(\.textScale) private var scale

    func body(content: Content) -> some View {
        content.font(.system(size: style.baseSize * scale, weight: style.weight, design: style.design))
    }
}

extension View {
    func appFont(_ style: AppFont) -> some View { modifier(AppFontModifier(style: style)) }
}

extension TextSize {
    /// SwiftUI's ⌘+ menu shortcut fires for neither ⌘= nor ⌘⇧= on a US keyboard, so catch both keys here.
    @MainActor static func handleBiggerTextKeys() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.shift, .numericPad, .capsLock])
            guard modifiers == .command, ["=", "+"].contains(event.charactersIgnoringModifiers) else { return event }
            let current = TextSize(rawValue: UserDefaults.standard.object(forKey: "textSize") as? Int ?? -1) ?? .standard
            UserDefaults.standard.set(current.bigger.rawValue, forKey: "textSize")
            return nil
        }
    }
}

struct TextSizeCommands: Commands {
    @AppStorage("textSize") private var textSize = TextSize.standard

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Button("Bigger Text") { textSize = textSize.bigger }
                .keyboardShortcut("+")
                .disabled(textSize == .extraLarge)
            Button("Smaller Text") { textSize = textSize.smaller }
                .keyboardShortcut("-")
                .disabled(textSize == .small)
            Button("Actual Size") { textSize = .standard }
                .keyboardShortcut("0")
                .disabled(textSize == .standard)
        }
    }
}
