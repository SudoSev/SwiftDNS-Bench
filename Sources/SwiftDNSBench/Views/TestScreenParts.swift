import SwiftUI
import UniformTypeIdentifiers

// Pieces both test screens (Benchmark and Web Test) are built from.

extension DNSBenchmarkEngine {
    /// A test is running: only one can run at a time.
    var isBusy: Bool { phase == .warmingUp || phase == .running || phase == .connecting }
}

extension TestKind {
    var screen: Screen {
        switch self {
        case .dnsBenchmark: .benchmark
        case .websiteTest: .webTest
        }
    }

    var title: String {
        switch self {
        case .dnsBenchmark: "DNS Benchmark"
        case .websiteTest: "Website Test"
        }
    }
}

// MARK: Idle

struct TestIdleView<Chips: View>: View {
    let title: String
    let lede: String
    let summary: String
    let canStart: Bool
    /// Why Start is off when another test is running.
    let blockedNote: String?
    let notice: String?
    let start: () -> Void
    @ViewBuilder let chips: Chips
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 0) {
            Text(title).appFont(.display).accessibilityAddTraits(.isHeader)
            Text(lede).appFont(.lede).padding(.top, 10)
            Button(action: start) {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill")
                    Text("Start Test").fontWeight(.semibold)
                    Text("\u{2318}R").foregroundStyle(.white.opacity(0.85))
                }
                .font(.system(size: 19 * scale))
                .foregroundStyle(.white)
                .frame(width: 300, height: 60)
                .background(Color.accentColor, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .keyboardShortcut("r")
            .disabled(!canStart)
            .opacity(canStart ? 1 : 0.5)
            .padding(.top, 36)
            if let blockedNote {
                Text(blockedNote).foregroundStyle(.secondary).padding(.top, 12)
            }
            if let notice {
                Text(notice).foregroundStyle(.red).padding(.top, 12)
            }
            HStack(spacing: 12) { chips }
                .padding(.horizontal, 28)
                .padding(.top, 32)
            Text(summary)
                .foregroundStyle(.secondary)
                .padding(.top, 28)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.bottom, 30)
        .frame(maxHeight: .infinity, alignment: .top) // fills the screen so the page header stays put
    }
}

struct IdleChip<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack { content }
            .padding(.horizontal, 16)
            .frame(maxWidth: 260 * scale, minHeight: 56 * scale)
            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// "42 servers" with an Edit link to another screen.
struct EditChip: View {
    let title: String
    let edit: () -> Void

    var body: some View {
        IdleChip { Text(title); Spacer(); Button("Edit", action: edit).buttonStyle(.link).accessibilityLabel("Edit \(title)") }
    }
}

// MARK: Hero

struct Hero<Trailing: View>: View {
    let leader: ServerResult?
    let fallbackTitle: String
    let avatarSize: CGFloat
    let pill: (text: String, fill: Color, textColor: Color)?
    let line: String
    var close: (() -> Void)?
    @ViewBuilder let trailing: Trailing
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack(spacing: 20) {
            if let leader {
                Avatar(name: leader.provider.isEmpty ? leader.name : leader.provider, colorHex: leader.colorHex, size: avatarSize)
            }
            VStack(alignment: .leading, spacing: 4) {
                // With large text in a narrow window the address moves to its own line, so the name isn't cut short.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) { title; address; badge }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 18) { title; badge }
                        address
                    }
                }
                Text(line)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            trailing
        }
        .padding(24)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .topTrailing) {
            if let close {
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Close results")
                    .padding(12)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
    }

    private var title: some View {
        Text(leader?.name ?? fallbackTitle)
            .font(.system(size: 28 * scale, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    @ViewBuilder private var address: some View {
        if let leader {
            Text(leader.shortAddress)
                .font(.system(size: 28 * scale, weight: .medium, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    @ViewBuilder private var badge: some View {
        if let pill {
            Text(pill.text)
                .appFont(.secondary)
                .fontWeight(.bold)
                .foregroundStyle(pill.textColor)
                .padding(.vertical, 4)
                .padding(.horizontal, 12)
                .background(pill.fill, in: Capsule())
                .fixedSize()
        }
    }
}

/// The running screens' Stop button.
struct StopButton: View {
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(\.textScale) private var scale

    var body: some View {
        Button(action: engine.stop) { Label("Stop", systemImage: "stop.fill") }
            .buttonStyle(OutlineButtonStyle(height: 48))
            .keyboardShortcut(.cancelAction)
            .frame(width: 140 * scale)
    }
}

/// Copies a server's address and says "Copied" for a moment.
struct CopyAddressButton: View {
    let address: String
    let proto: DNSProtocol
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(address, forType: .string)
            copied = true
        } label: {
            Label(copied ? "Copied" : WinnerText.copyLabel(for: proto), systemImage: copied ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(OutlineButtonStyle())
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

/// The results hero's buttons: copy the winner's address, run again.
struct ResultActions: View {
    let winner: ServerResult?
    let start: () -> Void
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 8) {
            if let winner {
                CopyAddressButton(address: winner.address, proto: winner.proto)
            }
            Button("Run Again", action: start)
                .buttonStyle(OutlineButtonStyle(height: 32))
                .keyboardShortcut("r")
        }
        .frame(width: 210 * scale)
        .padding(.trailing, 16) // clear of the close button
    }
}

// MARK: Running

/// Percent, a bar, a caption and the timing; `header` sits above (the Web Test's two steps).
struct ProgressBand<Header: View>: View {
    let fraction: Double
    let caption: String
    var warning: String?
    @ViewBuilder let header: Header
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 8) {
            header
            HStack(spacing: 20) {
                Text("\(Int(fraction * 100))%")
                    .font(.system(size: 40 * scale, weight: .bold))
                    .monospacedDigit()
                ProgressView(value: fraction).progressViewStyle(.linear)
                    .id(engine.phase) // a new bar per step, so it doesn't animate back down from 100%
                    .accessibilityLabel("Progress")
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(timing(at: context.date)).appFont(.lede).monospacedDigit()
                }
            }
            HStack {
                Text(caption)
                Spacer()
                if let warning { Text(warning).foregroundStyle(.orange) }
            }
            .monospacedDigit()
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
    }

    private func timing(at now: Date) -> String {
        let elapsed = "\(Format.duration(now.timeIntervalSince(engine.startedAt ?? now))) elapsed"
        guard let remaining = engine.estimatedRemaining(at: now) else { return elapsed }
        return "\(elapsed) \u{00B7} about \(Format.duration(remaining)) left"
    }
}

// MARK: Results

protocol ResultTab: Hashable, CaseIterable {
    var title: String { get }
}

/// Underlined tabs on the left, `trailing` (the Export CSV menu) on the right.
struct ResultTabBar<Tab: ResultTab, Trailing: View>: View {
    @Binding var selection: Tab
    @ViewBuilder let trailing: Trailing
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack {
            HStack(spacing: 28) {
                ForEach(Array(Tab.allCases), id: \.self) { option in
                    let isSelected = option == selection
                    Button { selection = option } label: {
                        Text(option.title)
                            .fontWeight(isSelected ? .semibold : .regular)
                            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                            .frame(height: 44 * scale)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(isSelected ? Color.accentColor : .clear).frame(height: 2)
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Results view")
            Spacer()
            trailing
        }
        .accessibilityElement(children: .contain)
        .padding(.horizontal, 28)
        .padding(.top, 14)
        .background(alignment: .bottom) { Divider().padding(.horizontal, 28) }
    }
}

extension CSVExport {
    /// "<test> <date>.csv" with " 2", " 3", ... added before the extension until the name is free.
    static func uniqueURL(in folder: URL, test: String, date: Date) -> URL {
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HH-mm"
        let base = "\(test) \(stamp.string(from: date))"
        var url = folder.appending(path: "\(base).csv")
        var copy = 2
        while FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            url = folder.appending(path: "\(base) \(copy).csv")
            copy += 1
        }
        return url
    }
}

/// Split button: the main part saves into the Settings folder, the menu asks for a location.
struct ExportCSVButton: View {
    let test: String
    let date: Date
    /// Built on click, not on every redraw: a run's CSV has thousands of cells.
    let csv: () -> String
    @State private var saved: URL?

    var body: some View {
        HStack(spacing: 10) {
            if let saved {
                Text("Saved to \(FileManager.default.displayName(atPath: saved.deletingLastPathComponent().path(percentEncoded: false)))")
                    .foregroundStyle(.secondary)
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([saved]) }
                    .buttonStyle(.link)
            }
            Menu {
                Button("Choose save location\u{2026}", action: chooseLocation)
            } label: {
                Text("Export CSV")
            } primaryAction: {
                write(to: CSVExport.uniqueURL(in: CSVExport.folder, test: test, date: date))
            }
            .fixedSize()
        }
        .onChange(of: date) { saved = nil }
    }

    private func chooseLocation() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = CSVExport.uniqueURL(in: CSVExport.folder, test: test, date: date).lastPathComponent
        panel.canCreateDirectories = true
        panel.directoryURL = CSVExport.folder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        write(to: url)
    }

    private func write(to url: URL) {
        do {
            try Data(csv().utf8).write(to: url, options: .atomic)
            saved = url
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
