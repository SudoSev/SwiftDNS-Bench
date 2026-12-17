import SwiftUI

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
        // The engine's state belongs to whichever test started it.
        switch engine.kind == .dnsBenchmark ? engine.phase : .idle {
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

    var body: some View {
        let servers = library.servers.count(where: \.isEnabled)
        let websites = library.websites.count(where: \.isEnabled)
        let lookups = LookupEstimate.lookups(servers: servers, websites: websites, rounds: rounds)
        let otherRunning = engine.kind != .dnsBenchmark && engine.isBusy
        ScrollView {
            VStack(spacing: 0) {
                TestIdleView(
                    title: "DNS Benchmark", lede: "Find the DNS server that answers your Mac fastest.",
                    summary: summary(lookups: lookups),
                    canStart: servers > 0 && websites > 0 && !otherRunning,
                    blockedNote: otherRunning ? "A Website Test is running." : nil,
                    notice: engine.kind == .dnsBenchmark ? engine.notice : nil,
                    start: start
                ) {
                    EditChip(title: "\(servers) servers") { show(.servers) }
                    EditChip(title: "\(websites) websites") { show(.websites) }
                    IdleChip { Text("Rounds"); Spacer(); RoundsControl(rounds: $rounds).fixedSize() }
                }
                SavedResults()
            }
        }
    }

    private func summary(lookups: Int) -> String {
        let line = "\(lookups.formatted()) lookups, \(LookupEstimate.text(lookups: lookups, parallelism: parallelism))"
        guard let current = SystemDNS.servers().first else { return line }
        return "\(line) \u{00B7} Your current DNS: \(current)"
    }
}

/// The best server across saved runs and the last few runs; nothing until a DNS Benchmark is saved.
private struct SavedResults: View {
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale

    var body: some View {
        let speeds = ServerSpeed.all(in: library.runs)
        let recent = library.runs.filter { $0.kind == .dnsBenchmark }.prefix(5)
        if let best = speeds.values.min(by: { $0.average < $1.average }) {
            let system = library.servers.first(where: \.isSystem).flatMap { speeds[$0.id] }
            VStack(alignment: .leading, spacing: 0) {
                Text("Best DNS server").fontWeight(.semibold).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
                bestCard(best, system: system).padding(.top, 10)
                Text("Recent results").fontWeight(.semibold).foregroundStyle(.primary).accessibilityAddTraits(.isHeader).padding(.top, 28)
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 0) {
                    ForEach(Array(recent)) { run in
                        Divider()
                        recentRow(run)
                    }
                    Divider()
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.bottom, 28)
        }
    }

    private func bestCard(_ best: ServerSpeed, system: ServerSpeed?) -> some View {
        let server = best.latest
        return HStack(spacing: 16) {
            HStack(spacing: 16) {
                Avatar(name: server.avatarName, colorHex: server.colorHex, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(server.name).appFont(.lede).fontWeight(.semibold).lineLimit(1)
                    Text(server.shortAddress).appFont(.mono).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Format.ms(best.average)) ms average across \(Self.count(best.tests, "test"))")
                    if let line = WinnerText.bestLine(best: best, system: system) {
                        Text(line).foregroundStyle(.green)
                    }
                }
                .appFont(.secondary)
                .lineLimit(1)
                .fixedSize()
            }
            .accessibilityElement(children: .combine)
            CopyAddressButton(address: server.address, proto: server.proto)
                .frame(width: 190 * scale)
        }
        .padding(16)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }

    private func recentRow(_ run: BenchmarkRun) -> some View {
        let winner = run.winner
        return GridRow {
            Text(HistoryText.when(run.date)).fixedSize()
            Group {
                if let winner {
                    HStack(spacing: 8) {
                        Avatar(name: winner.avatarName, colorHex: winner.colorHex, size: 22)
                        Text(winner.name).lineLimit(1)
                        Text("\(Format.ms(winner.score)) ms").appFont(.mono).fontWeight(.semibold).fixedSize()
                    }
                } else {
                    Text("No server answered").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(Self.count(run.results.count, "server")).fixedSize()
            Text(Self.count(run.domains.count, "website")).fixedSize()
            Text(Self.count(run.rounds, "round")).fixedSize()
            Button("Open") { engine.show(run) }
                .buttonStyle(.link)
                .accessibilityLabel("Open results from \(HistoryText.when(run.date))")
                .disabled(engine.isBusy)
        }
        .appFont(.secondary)
        .monospacedDigit()
        .frame(minHeight: 40 * scale)
    }

    private static func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }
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
                .accessibilityLabel("\(option) \(option == 1 ? "round" : "rounds")")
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
                leader: leader, fallbackTitle: engine.phase == .warmingUp ? "Warming up connections" : "Connecting to servers", avatarSize: 64,
                pill: leader == nil ? nil : ("Leading so far", Color(hex: "#FF9F0A"), Color(hex: "#2B1A00")),
                line: leaderLine(leader, ranked: ranked)
            ) {
                StopButton()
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
        ProgressBand(
            fraction: engine.total == 0 ? 0 : Double(engine.completed) / Double(engine.total),
            caption: "Round \(max(1, engine.round)) of \(engine.run?.rounds ?? 1) \u{00B7} \(engine.completed.formatted()) of \(engine.total.formatted()) lookups",
            warning: (engine.run?.failedLookups ?? 0) > 0 ? "\(engine.run?.failedLookups ?? 0) failed lookups" : nil
        ) {}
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
        .accessibilityElement(children: .combine)
    }
}

// MARK: Finished

enum ResultsTab: ResultTab {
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
    @State private var tab = ResultsTab.leaderboard
    /// Nil means the suggested servers; kept here so switching tabs keeps the choice.
    @State private var compareChoice: CompareChoice?

    var body: some View {
        VStack(spacing: 0) {
            hero
            ResultTabBar(selection: $tab) {
                ExportCSVButton(test: "DNS Benchmark", date: run.date, csv: { CSVExport.benchmarkCSV(run) })
            }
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
            ResultActions(winner: winner, start: start)
        }
    }
}
