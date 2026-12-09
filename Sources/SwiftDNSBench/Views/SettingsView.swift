import SwiftUI

struct SettingsView: View {
    @AppStorage("textSize") private var textSize = TextSize.standard
    @AppStorage("timeoutSeconds") private var timeoutSeconds = 2.0
    @AppStorage("parallelLookups") private var parallelLookups = 4
    @AppStorage("testMode") private var testMode = TestMode.realWorld
    @AppStorage(Theme.key) private var theme = Theme.system
    @AppStorage(CSVExport.folderKey) private var exportFolder = ""

    var body: some View {
        TabView {
            appearance
                .tabItem { Label("Appearance", systemImage: "circle.lefthalf.filled") }
            testing
                .tabItem { Label("Testing", systemImage: "speedometer") }
            export
                .tabItem { Label("Export", systemImage: "square.and.arrow.up") }
        }
        .onChange(of: theme) { theme.apply() }
        .frame(width: 720)
        .appFont(.body) // inside the scale below, so it reads the chosen size
        .controlSize(textSize.controlSize)
        .environment(\.textScale, textSize.scale)
    }

    private var appearance: some View {
        Form {
            Section {
                Picker("Theme", selection: $theme) {
                    ForEach(Theme.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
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

    private var testing: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    HStack {
                        Text("Timeout")
                        Spacer()
                        Text(timeoutText).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $timeoutSeconds, in: 0.5...5, step: 0.25)
                        .labelsHidden()
                        .accessibilityLabel("Timeout")
                        .accessibilityValue(timeoutText)
                }
            } footer: {
                Text("A lookup slower than this counts as failed.")
                    .appFont(.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading) // short footers otherwise sit at the trailing edge
            }
            Section {
                Picker("Parallel lookups", selection: $parallelLookups) {
                    ForEach([2, 4, 8, 16], id: \.self) { Text("\($0)").tag($0) }
                }
                Picker("Mode", selection: $testMode) {
                    ForEach(TestMode.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text(testMode.summary)
                    .appFont(.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var timeoutText: String { "\(Int((timeoutSeconds * 1000).rounded())) ms" }

    private var export: some View {
        Form {
            Section {
                LabeledContent("Save CSV files to") {
                    HStack(spacing: 10) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: folder.path(percentEncoded: false)))
                            .resizable()
                            .frame(width: 18, height: 18)
                            .accessibilityHidden(true)
                        Text(FileManager.default.displayName(atPath: folder.path(percentEncoded: false)))
                            .help(folder.path(percentEncoded: false))
                        Button("Choose\u{2026}", action: chooseFolder)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Reads `exportFolder` so the row updates when it changes.
    private var folder: URL {
        _ = exportFolder
        return CSVExport.folder
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.directoryURL = folder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        exportFolder = url.path(percentEncoded: false)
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

private extension TestMode {
    var summary: String {
        switch self {
        case .realWorld: "Looks up each website the way your browser does, so popular ones often come from the cache."
        case .cached: "Fills every server's cache first, then times pure response speed."
        case .uncached: "Adds a random subdomain to each lookup, so every answer is a cache miss."
        }
    }
}
