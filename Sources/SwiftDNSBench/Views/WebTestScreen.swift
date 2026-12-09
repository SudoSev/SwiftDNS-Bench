import SwiftUI

struct WebTestScreen: View {
    /// Switches the rail to another screen.
    let show: (Screen) -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @AppStorage("timeoutSeconds") private var timeoutSeconds = 2.0
    @AppStorage("parallelLookups") private var parallelLookups = 4

    var body: some View {
        // The engine's state belongs to whichever test started it.
        switch engine.kind == .websiteTest ? engine.phase : .idle {
        case .idle:
            IdleView(show: show, parallelism: parallelLookups, start: start)
        case .warmingUp, .running, .connecting:
            RunningView()
        case .finished:
            if let run = engine.run { ResultsView(run: run, start: start) }
        }
    }

    private func start() {
        // The engine fixes the rounds, mode and record type for a website test.
        let config = BenchmarkConfig(
            rounds: 1, timeout: timeoutSeconds, parallelism: parallelLookups,
            delayMs: 0, recordType: .a, mode: .realWorld, shuffle: true
        )
        engine.start(
            kind: .websiteTest,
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
    let parallelism: Int
    let start: () -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library

    var body: some View {
        let servers = library.servers.count(where: \.isEnabled)
        let websites = library.websites.count(where: \.isEnabled)
        let lookups = LookupEstimate.lookups(servers: servers, websites: websites, rounds: 1)
        let otherRunning = engine.kind != .websiteTest && engine.isBusy
        TestIdleView(
            title: "Website Response Test", lede: "Find the DNS server that sends you to the nearest copy of each website.",
            summary: summary(lookups: lookups, websites: websites),
            canStart: servers > 0 && websites > 0 && !otherRunning,
            blockedNote: otherRunning ? "A DNS Benchmark is running." : nil,
            notice: engine.kind == .websiteTest ? engine.notice : nil,
            start: start
        ) {
            EditChip(title: "\(servers) servers") { show(.servers) }
            EditChip(title: "\(websites) websites") { show(.websites) }
        }
    }

    private func summary(lookups: Int, websites: Int) -> String {
        let line = "\(lookups.formatted()) lookups, \(LookupEstimate.webText(lookups: lookups, parallelism: parallelism, websites: websites))"
        guard let current = SystemDNS.servers().first else { return line }
        return "\(line) \u{00B7} Your current DNS: \(current)"
    }
}

// MARK: Running

private struct RunningView: View {
    @Environment(DNSBenchmarkEngine.self) private var engine

    var body: some View {
        let run = engine.run
        let report = run?.destinationReport
        let ranked = run.flatMap { run in report?.ranked(run.results) } ?? []
        let leader = ranked.first.flatMap { report?.summaries[$0.id] == nil ? nil : $0 }
        VStack(alignment: .leading, spacing: 0) {
            Hero(
                leader: leader, fallbackTitle: "Looking up websites", avatarSize: 64,
                pill: leader == nil ? nil : ("Nearest so far", Color(hex: "#FF9F0A"), Color(hex: "#2B1A00")),
                line: leader.map { WinnerText.webLine(report?.summaries[$0.id], soFar: true) } ?? "Waiting for the first connections"
            ) {
                StopButton()
            }
            band
            if let report {
                WebLeaderboardView(
                    results: leader == nil ? ranked[...] : ranked.dropFirst(), firstRank: leader == nil ? 1 : 2,
                    report: report, detailed: false
                )
                .padding(.horizontal, 28)
                .padding(.top, 14)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .transaction { $0.animation = nil }
    }

    private var band: some View {
        let connecting = engine.phase == .connecting
        return ProgressBand(
            fraction: engine.total == 0 ? 0 : Double(engine.completed) / Double(engine.total),
            caption: "\(engine.completed.formatted()) of \(engine.total.formatted()) \(connecting ? "connections" : "lookups")"
        ) {
            HStack(spacing: 24) {
                step("Looking up websites", number: 1, isDone: connecting, isCurrent: !connecting)
                step("Connecting to websites", number: 2, isDone: false, isCurrent: connecting)
                Spacer()
                Text("Step \(connecting ? 2 : 1) of 2").foregroundStyle(.secondary)
            }
        }
    }

    private func step(_ title: String, number: Int, isDone: Bool, isCurrent: Bool) -> some View {
        HStack(spacing: 8) {
            Group {
                if isDone {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Image(systemName: "\(number).circle.fill").foregroundStyle(isCurrent ? Color.accentColor : .secondary)
                }
            }
            Text(title)
                .fontWeight(isCurrent ? .semibold : .regular)
                .foregroundStyle(isCurrent || isDone ? Color.primary : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Results

private enum WebResultsTab: ResultTab {
    case leaderboard, websites

    var title: String {
        switch self {
        case .leaderboard: "Leaderboard"
        case .websites: "Websites"
        }
    }
}

private struct ResultsView: View {
    let run: BenchmarkRun
    let start: () -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @State private var tab = WebResultsTab.leaderboard

    var body: some View {
        let report = run.destinationReport
        let ranked = report?.ranked(run.results) ?? []
        VStack(spacing: 0) {
            hero(report)
            ResultTabBar(selection: $tab) {
                Menu("Export CSV") {
                    Button("Results\u{2026}") { CSVExport.save(CSVExport.websiteTestCSV(run), test: "Website Test", date: run.date) }
                    Button("Connection times\u{2026}") {
                        CSVExport.save(CSVExport.connectionTimesCSV(run), test: "Website Test", date: run.date, suffix: " connection times")
                    }
                }
                .fixedSize()
            }
            if let report {
                switch tab {
                case .leaderboard:
                    WebLeaderboardView(results: ranked[...], firstRank: 1, report: report, detailed: true)
                        .padding(.horizontal, 28)
                        .padding(.top, 8)
                case .websites:
                    HeatmapView(
                        servers: ranked.filter { server in run.domains.contains { report.time(server.id, $0) != nil } },
                        domains: run.domains,
                        value: { report.time($0.id, $1) },
                        outlineLabel: "Nearest"
                    )
                }
            } else {
                Spacer()
            }
        }
    }

    private func hero(_ report: DestinationReport?) -> some View {
        let winner = report?.winner(among: run.results)
        let summary = winner.flatMap { report?.summaries[$0.id] }
        return Hero(
            leader: winner, fallbackTitle: "No server answered", avatarSize: 72,
            pill: winner == nil ? nil : ("Sends you nearest", Color(hex: "#30D158"), Color(hex: "#0B2E14")),
            line: WinnerText.webLine(summary),
            close: engine.dismiss
        ) {
            ResultActions(winner: winner, start: start)
        }
    }
}

// MARK: Leaderboard

/// The ranked servers with the share of websites each sent you nearest to: the running list and the results table.
private struct WebLeaderboardView: View {
    let results: ArraySlice<ServerResult>
    let firstRank: Int
    let report: DestinationReport
    /// Adds the Type column and taller rows.
    let detailed: Bool
    @Environment(\.textScale) private var scale

    // Minimums fit a 960 pt window at Extra Large text.
    private enum Column {
        static let rank: CGFloat = 36
        static let minServer: CGFloat = 130
        static let address: CGFloat = 170
        /// Address and bar give way first when text is large, so every column stays visible.
        static let minAddress: CGFloat = 110
        static let minBar: CGFloat = 60
        static let type: CGFloat = 56
        static let extra: CGFloat = 76
        static let nearest: CGFloat = 76
        static let spacing: CGFloat = 10
    }

    var body: some View {
        let largest = report.summaries.values.map(\.averageExtra).max() ?? 0
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { offset, result in
                        row(result, rank: firstRank + offset, largest: largest)
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: Column.spacing) {
            Text("Rank").frame(width: Column.rank * scale, alignment: .leading)
            Text("Server").frame(minWidth: Column.minServer * scale, maxWidth: .infinity, alignment: .leading)
            Text("Address").frame(minWidth: Column.minAddress * scale, maxWidth: Column.address * scale, alignment: .leading)
            if detailed { Text("Type").frame(width: Column.type * scale, alignment: .leading) }
            Text("Extra time, shorter is better").frame(minWidth: Column.minBar * scale, maxWidth: .infinity, alignment: .leading).lineLimit(1)
            Text("Extra").frame(width: Column.extra * scale, alignment: .trailing)
            Text("Nearest").frame(width: Column.nearest * scale, alignment: .trailing)
        }
        .appFont(.secondary)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 34 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func row(_ result: ServerResult, rank: Int, largest: Double) -> some View {
        let summary = report.summaries[result.id]
        return HStack(spacing: Column.spacing) {
            Text("\(rank)").foregroundStyle(.secondary).frame(width: Column.rank * scale, alignment: .leading)
            HStack(spacing: 10) {
                Avatar(name: result.avatarName, colorHex: result.colorHex, size: detailed ? 28 : 24)
                Text(result.name).fontWeight(detailed && rank == 1 && summary != nil ? .semibold : .regular).lineLimit(1)
                if result.isSystem { YourDNSBadge() }
            }
            .frame(minWidth: Column.minServer * scale, maxWidth: .infinity, alignment: .leading)
            Text(result.shortAddress)
                .appFont(.mono)
                .foregroundStyle(detailed ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(minWidth: Column.minAddress * scale, maxWidth: Column.address * scale, alignment: .leading)
            if detailed { ProtocolBadge(proto: result.proto).frame(width: Column.type * scale, alignment: .leading) }
            if let summary {
                // A zero extra has nothing to draw.
                ScoreBar(fraction: largest > 0 ? summary.averageExtra / largest : 0, colorHex: result.colorHex)
                    .frame(minWidth: Column.minBar * scale, maxWidth: .infinity)
                Text("+\(Format.ms(summary.averageExtra)) ms").fontWeight(.semibold).frame(width: Column.extra * scale, alignment: .trailing)
                Text("\(summary.nearest) of \(summary.websites)").frame(width: Column.nearest * scale, alignment: .trailing)
            } else {
                Text("No connections")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(height: (detailed ? 44 : 32) * scale)
        .background(result.isSystem ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .bottom) { if detailed { Divider() } }
    }
}
