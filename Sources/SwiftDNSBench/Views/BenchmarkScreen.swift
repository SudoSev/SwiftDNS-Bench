import SwiftUI
import UniformTypeIdentifiers

struct BenchmarkScreen: View {
    /// Switches the rail to another screen.
    let show: (Screen) -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @AppStorage("rounds") private var rounds = 3
    @AppStorage("timeoutSeconds") private var timeoutSeconds = 2.0
    @AppStorage("parallelLookups") private var parallelLookups = 4
    @AppStorage("testMode") private var testMode = TestMode.realWorld

    var body: some View {
        switch engine.phase {
        case .idle:
            IdleView(show: show, rounds: $rounds, parallelism: parallelLookups, start: start)
        case .warmingUp, .running, .connecting:
            RunningView()
        case .finished:
            if let run = engine.run { ResultsView(run: run, start: start) }
        }
    }

    private func start() {
        let config = BenchmarkConfig(
            rounds: rounds, timeout: timeoutSeconds, parallelism: parallelLookups,
            delayMs: 0, recordType: .a, mode: testMode, shuffle: true
        )
        engine.start(
            servers: library.servers.filter(\.isEnabled),
            domains: library.websites.filter(\.isEnabled).map(\.domain),
            config: config,
            onFinish: library.addRun
        )
    }
}

// MARK: Idle

private struct IdleView: View {
    let show: (Screen) -> Void
    @Binding var rounds: Int
    let parallelism: Int
    let start: () -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale

    var body: some View {
        let servers = library.servers.count(where: \.isEnabled)
        let websites = library.websites.count(where: \.isEnabled)
        let lookups = LookupEstimate.lookups(servers: servers, websites: websites, rounds: rounds)
        let canStart = servers > 0 && websites > 0
        VStack(spacing: 0) {
            Text("DNS Benchmark").appFont(.display)
            Text("Find the DNS server that answers your Mac fastest.").appFont(.lede).padding(.top, 10)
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
            if let notice = engine.notice {
                Text(notice).foregroundStyle(.red).padding(.top, 12)
            }
            HStack(spacing: 12) {
                chip { Text("\(servers) servers"); Spacer(); Button("Edit") { show(.servers) }.buttonStyle(.link) }
                chip { Text("\(websites) websites"); Spacer(); Button("Edit") { show(.websites) }.buttonStyle(.link) }
                chip { Text("Rounds"); Spacer(); RoundsControl(rounds: $rounds).fixedSize() }
            }
            .padding(.horizontal, 28)
            .padding(.top, 32)
            Text(summary(lookups: lookups))
                .foregroundStyle(.secondary)
                .padding(.top, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 30)
    }

    private func summary(lookups: Int) -> String {
        let line = "\(lookups.formatted()) lookups, \(LookupEstimate.text(lookups: lookups, parallelism: parallelism))"
        guard let current = SystemDNS.servers().first else { return line }
        return "\(line) \u{00B7} Your current DNS: \(current)"
    }

    private func chip<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(content: content)
            .padding(.horizontal, 16)
            .frame(maxWidth: 260 * scale, minHeight: 56 * scale)
            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct RoundsControl: View {
    @Binding var rounds: Int
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack(spacing: 2) {
            ForEach([1, 3, 5, 10], id: \.self) { option in
                let isSelected = option == rounds
                Button { rounds = option } label: {
                    Text("\(option)")
                        .appFont(.secondary)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 11)
                        .frame(height: 28 * scale)
                        .background(isSelected ? Color.accentColor : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Color(nsColor: .textBackgroundColor), in: Capsule())
        .overlay { Capsule().strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Rounds")
    }
}

// MARK: Hero

private struct Hero<Trailing: View>: View {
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
                HStack(spacing: 18) {
                    Text(leader?.name ?? fallbackTitle)
                        .font(.system(size: 36 * scale, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    if let leader {
                        Text(leader.shortAddress)
                            .font(.system(size: 36 * scale, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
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
                Text(line)
            }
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
}

// MARK: Running

private struct RunningView: View {
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(\.textScale) private var scale

    var body: some View {
        let ranked = engine.run?.ranked ?? []
        let leader = ranked.first { $0.successes > 0 }
        let rows = leader == nil ? ranked[...] : ranked.dropFirst()
        let slowest = ScoreBar.fullWidthScore(ranked)
        VStack(alignment: .leading, spacing: 0) {
            Hero(
                leader: leader, fallbackTitle: "Connecting to servers", avatarSize: 64,
                pill: leader == nil ? nil : ("Leading so far", Color(hex: "#FF9F0A"), Color(hex: "#2B1A00")),
                line: leaderLine(leader, ranked: ranked)
            ) {
                Button(action: engine.stop) { Label("Stop", systemImage: "stop.fill") }
                    .buttonStyle(OutlineButtonStyle(height: 48))
                    .keyboardShortcut(.cancelAction)
                    .frame(width: 140 * scale)
            }
            progressBand
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { offset, result in
                        row(result, rank: offset + (leader == nil ? 1 : 2), slowest: slowest)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)
            .overlay(alignment: .top) { Divider().padding(.horizontal, 28) }
            .padding(.top, 14)
        }
        .transaction { $0.animation = nil }
    }

    private func leaderLine(_ leader: ServerResult?, ranked: [ServerResult]) -> String {
        guard let leader else { return "Waiting for the first answers" }
        let average = "\(Format.ms(leader.score)) ms average so far"
        guard let second = ranked.dropFirst().first(where: { $0.successes > 0 }) else { return average }
        return "\(average) \u{00B7} \(Format.ms(second.score - leader.score)) ms ahead of \(second.name)"
    }

    private var progressBand: some View {
        let fraction = engine.total == 0 ? 0 : Double(engine.completed) / Double(engine.total)
        return VStack(spacing: 8) {
            HStack(spacing: 20) {
                Text("\(Int(fraction * 100))%")
                    .font(.system(size: 40 * scale, weight: .bold))
                    .monospacedDigit()
                ProgressView(value: fraction).progressViewStyle(.linear)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(timing(at: context.date)).appFont(.lede).monospacedDigit()
                }
            }
            HStack {
                Text("Round \(max(1, engine.round)) of \(engine.run?.rounds ?? 1) \u{00B7} \(engine.completed.formatted()) of \(engine.total.formatted()) lookups")
                Spacer()
                if let failed = engine.run?.failedLookups, failed > 0 {
                    Text("\(failed) failed lookups").foregroundStyle(.orange)
                }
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

    private func row(_ result: ServerResult, rank: Int, slowest: Double) -> some View {
        HStack(spacing: 10) {
            Text("\(rank)").foregroundStyle(.secondary).frame(width: 34 * scale, alignment: .leading)
            HStack(spacing: 10) {
                Avatar(name: result.provider.isEmpty ? result.name : result.provider, colorHex: result.colorHex, size: 24)
                Text(result.name).lineLimit(1)
                if result.isSystem { YourDNSBadge() }
                Text(result.shortAddress).appFont(.mono).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            .frame(width: 380 * scale, alignment: .leading)
            if result.successes > 0 {
                ScoreBar(fraction: result.score / slowest, colorHex: result.colorHex)
                Text("\(Format.ms(result.score)) ms")
                    .fontWeight(.bold)
                    .frame(width: 76 * scale, alignment: .trailing)
            } else {
                Text("No answers yet").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 10)
        .frame(height: 32 * scale)
        .background(result.isSystem ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: Finished

enum ResultsTab: CaseIterable {
    case leaderboard, charts, websites, compare

    var title: String {
        switch self {
        case .leaderboard: "Leaderboard"
        case .charts: "Charts"
        case .websites: "Websites"
        case .compare: "Compare"
        }
    }
}

private struct ResultsView: View {
    let run: BenchmarkRun
    let start: () -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(\.textScale) private var scale
    @State private var tab = ResultsTab.leaderboard
    /// Nil means the suggested servers; kept here so switching tabs keeps the choice.
    @State private var compareChoice: CompareChoice?
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            hero
            tabBar
            switch tab {
            case .leaderboard: LeaderboardView(run: run)
            case .charts: ChartsView(run: run)
            case .websites: HeatmapView(run: run)
            case .compare: CompareView(run: run, choice: $compareChoice)
            }
        }
        .onChange(of: run.id) { compareChoice = nil }
    }

    private var hero: some View {
        let winner = run.winner
        return Hero(
            leader: winner, fallbackTitle: "No server answered", avatarSize: 72,
            pill: winner == nil ? nil : ("Fastest", Color(hex: "#30D158"), Color(hex: "#0B2E14")),
            line: winner.map { WinnerText.heroLine(winner: $0, system: run.systemResult) } ?? "Check your network connection",
            close: engine.dismiss
        ) {
            VStack(spacing: 8) {
                if let winner {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(winner.address, forType: .string)
                        copied = true
                    } label: {
                        Label(copied ? "Copied" : WinnerText.copyLabel(for: winner.proto), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(OutlineButtonStyle())
                }
                Button("Run Again", action: start)
                    .buttonStyle(OutlineButtonStyle(height: 32))
                    .keyboardShortcut("r")
            }
            .frame(width: 210 * scale)
            .padding(.trailing, 16) // clear of the close button
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }

    private var tabBar: some View {
        HStack {
            HStack(spacing: 28) {
                ForEach(ResultsTab.allCases, id: \.self) { option in
                    let isSelected = option == tab
                    Button { tab = option } label: {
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
            Spacer()
            Menu("Export CSV") {
                Button("Results\u{2026}") { save(CSVExport.resultsCSV(run), suffix: "") }
                Button("Per website\u{2026}") { save(CSVExport.perWebsiteCSV(run), suffix: " per website") }
            }
            .fixedSize()
        }
        .padding(.horizontal, 28)
        .padding(.top, 14)
        .background(alignment: .bottom) { Divider().padding(.horizontal, 28) }
    }

    private func save(_ csv: String, suffix: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HH-mm"
        panel.nameFieldStringValue = "DNS Benchmark \(stamp.string(from: run.date))\(suffix).csv"
        panel.canCreateDirectories = true
        panel.directoryURL = CSVExport.folder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(csv.utf8).write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
