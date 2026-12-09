import SwiftUI

struct SettingsView: View {
    @AppStorage("textSize") private var textSize = TextSize.standard

    var body: some View {
        TabView {
            appearance
                .tabItem { Label("Appearance", systemImage: "textformat.size") }
        }
        .frame(width: 720)
        .appFont(.body) // inside the scale below, so it reads the chosen size
        .controlSize(textSize.controlSize)
        .environment(\.textScale, textSize.scale)
    }

    private var appearance: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 16) {
                    Text("Text size").frame(width: 90, alignment: .leading).padding(.top, 4)
                    sizePicker
                }
            }
            Section {
                preview
            } footer: {
                Text("View menu: \u{2318}+ bigger, \u{2318}\u{2212} smaller, \u{2318}0 default size")
                    .appFont(.secondary)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var sizePicker: some View {
        let value = Binding(
            get: { Double(textSize.rawValue) },
            set: { textSize = TextSize(rawValue: Int($0.rounded())) ?? .standard }
        )
        return VStack(spacing: 2) {
            HStack(spacing: 14) {
                Text("A").appFont(.secondary).accessibilityHidden(true)
                Slider(value: value, in: 0...4, step: 1)
                    .labelsHidden() // a Form otherwise reserves a label column and shrinks the slider
                    .accessibilityLabel("Text size")
                    .accessibilityValue(textSize.title)
                Text("A").font(.system(size: 24 * textSize.scale)).accessibilityHidden(true)
            }
            // Hidden "A"s reuse the row above so each name lines up with its tick.
            HStack(spacing: 14) {
                Text("A").appFont(.secondary).hidden()
                Text("Extra Large").appFont(.secondary).hidden()
                    .frame(maxWidth: .infinity)
                    .overlay { stepNames }
                Text("A").font(.system(size: 24 * textSize.scale)).hidden()
            }
            .accessibilityHidden(true)
        }
    }

    private var stepNames: some View {
        GeometryReader { geo in
            ForEach(TextSize.allCases, id: \.self) { size in
                Text(size.title)
                    .appFont(.secondary)
                    .foregroundStyle(size == textSize ? Color.primary : Color.secondary)
                    .fixedSize()
                    .position(x: geo.size.width * CGFloat(size.rawValue) / 4, y: geo.size.height / 2)
            }
        }
    }

    private var preview: some View {
        HStack(spacing: 12) {
            Text("CF")
                .font(.system(size: 12 * textSize.scale, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color(red: 0xF3 / 255, green: 0x80 / 255, blue: 0x20 / 255)))
            VStack(alignment: .leading) {
                Text("Cloudflare")
                Text("1.1.1.1")
                    .font(.system(size: 13 * textSize.scale, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("24.9 ms").fontWeight(.semibold)
        }
        .accessibilityElement(children: .combine)
    }
}
