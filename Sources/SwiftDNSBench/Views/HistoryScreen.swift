// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import SwiftUI

/// The words in the History table.
enum HistoryText {
    /// "Today 21:14", "Yesterday 18:40" or "Dec 6, 22:30", with the time in the locale's format.
    static func when(_ date: Date, now: Date = .now, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let time = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone))
        if calendar.isDate(date, inSameDayAs: now) { return "Today \(time)" }
        if calendar.isDate(date, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: now) ?? now) { return "Yesterday \(time)" }
        let day = date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day())
        return "\(day), \(time)"
    }

    /// "42 servers, 100 websites, 3 rounds"; a Website Test has no rounds to show.
    static func setup(servers: Int, websites: Int, rounds: Int?) -> String {
        let line = "\(count(servers, "server")), \(count(websites, "website"))"
        return rounds.map { "\(line), \(count($0, "round"))" } ?? line
    }

    private static func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }
}

enum HistoryFilter: CaseIterable {
    case all, benchmark, websiteTest

    var title: String {
        switch self {
        case .all: "All"
        case .benchmark: TestKind.dnsBenchmark.title
        case .websiteTest: TestKind.websiteTest.title
        }
    }

    func apply(to runs: [BenchmarkRun]) -> [BenchmarkRun] {
        switch self {
        case .all: runs
        case .benchmark: runs.filter { $0.kind == .dnsBenchmark }
        case .websiteTest: runs.filter { $0.kind == .websiteTest }
        }
    }
}

struct HistoryScreen: View {
    /// Switches the rail to another screen.
    let show: (Screen) -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale
    @State private var pendingDelete: BenchmarkRun.ID?
    @State private var filter = HistoryFilter.all

    // These fit a 960 pt window at Extra Large text. Only Winner flexes: an HStack hands spare width to flexible
    // columns in turn, and a second one would take what Winner needs before Winner's turn comes.
    private enum Column {
        static let when: CGFloat = 100
        static let test: CGFloat = 26
        static let minWinner: CGFloat = 130
        static let result: CGFloat = 80
        static let setup: CGFloat = 110
        static let took: CGFloat = 52
        static let actions: CGFloat = 70
        static let spacing: CGFloat = 10
    }

    var body: some View {
        if library.runs.isEmpty {
            VStack(spacing: 6) {
                Text("No runs yet").appFont(.title)
                Text("Finished tests show up here.").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                HStack {
                    Picker("Test", selection: $filter) {
                        ForEach(HistoryFilter.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    Spacer()
                    Text("\(library.runs.count) of \(LibraryStore.runLimit) runs kept")
                        .appFont(.secondary)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 14)
                .padding(.bottom, 8)
                header
                let runs = filter.apply(to: library.runs)
                if runs.isEmpty {
                    Text("No \(filter.title) runs yet.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(runs) { row($0) }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .confirmationDialog(
                "Delete this run?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { id in
                Button("Delete", role: .destructive) { delete(id) }
            }
        }
    }

    private var header: some View {
        HStack(spacing: Column.spacing) {
            Text("When").frame(width: Column.when * scale, alignment: .leading)
            // The icons need no header: the filter above names the tests.
            Color.clear.frame(width: Column.test * scale, height: 1)
            Text("Winner").frame(minWidth: Column.minWinner * scale, maxWidth: .infinity, alignment: .leading)
            Text("Result").frame(width: Column.result * scale, alignment: .leading)
            Text("Setup").frame(width: Column.setup * scale, alignment: .leading)
            Text("Took").frame(width: Column.took * scale, alignment: .leading)
            Color.clear.frame(width: Column.actions * scale, height: 1)
        }
        .appFont(.secondary)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 34 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func row(_ run: BenchmarkRun) -> some View {
        let report = run.destinationReport
        let isWeb = run.kind == .websiteTest
        let winner = isWeb ? report?.winner(among: run.results) : run.winner
        let extra = winner.flatMap { report?.summaries[$0.id] }?.averageExtra
        let result = isWeb ? extra.map { "+\(Format.ms($0)) ms" } : winner.map { "\(Format.ms($0.score)) ms" }
        return HStack(spacing: Column.spacing) {
            Text(HistoryText.when(run.date)).frame(width: Column.when * scale, alignment: .leading)
            Image(systemName: run.kind.screen.symbol)
                .foregroundStyle(.secondary)
                .frame(width: Column.test * scale, alignment: .leading)
                .help(run.kind.title)
                .accessibilityLabel(run.kind.title)
            if let winner {
                HStack(spacing: 10) {
                    Avatar(name: winner.avatarName, colorHex: winner.colorHex, size: 28)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(winner.name).fontWeight(.semibold).lineLimit(1)
                        Text(winner.shortAddress)
                            .appFont(.mono)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .frame(minWidth: Column.minWinner * scale, maxWidth: .infinity, alignment: .leading)
                Text(result ?? "\u{2013}")
                    .appFont(.mono)
                    .fontWeight(.semibold)
                    .frame(width: Column.result * scale, alignment: .leading)
            } else {
                Text("No server answered")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: Column.minWinner * scale, maxWidth: .infinity, alignment: .leading)
                Text("\u{2013}").foregroundStyle(.secondary).frame(width: Column.result * scale, alignment: .leading)
            }
            Text(HistoryText.setup(servers: run.results.count, websites: run.domains.count, rounds: isWeb ? nil : run.rounds))
                .appFont(.secondary)
                .lineLimit(2)
                .frame(width: Column.setup * scale, alignment: .leading)
            Text(Format.duration(run.duration)).appFont(.secondary)
                .frame(width: Column.took * scale, alignment: .leading)
            HStack(spacing: 4) {
                Button("Open") {
                    engine.show(run)
                    show(run.kind.screen)
                }
                .disabled(engine.isBusy)
                Button { pendingDelete = run.id } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Delete run")
            }
            .frame(width: Column.actions * scale, alignment: .trailing)
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(height: 52 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func delete(_ id: BenchmarkRun.ID) {
        if engine.run?.id == id { engine.dismiss() }
        library.deleteRun(id)
    }
}
