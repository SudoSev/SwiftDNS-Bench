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

    var body: some View {
        if library.runs.isEmpty {
            VStack(spacing: 6) {
                Text("No runs yet").appFont(.title).accessibilityAddTraits(.isHeader)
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
                    .accessibilityLabel("Test")
                    .fixedSize()
                    Spacer()
                    Text("\(library.runs.count) of \(LibraryStore.runLimit) runs kept")
                        .appFont(.secondary)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 14)
                .padding(.bottom, 8)
                let runs = filter.apply(to: library.runs)
                if runs.isEmpty {
                    Text("No \(filter.title) runs yet.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // A Grid sizes each column to its widest cell at any text size; Winner and Setup share what's left.
                    ScrollView {
                        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
                            header
                            Divider()
                            ForEach(runs) { run in
                                row(run)
                                Divider()
                            }
                        }
                        .padding(.horizontal, 12)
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
        GridRow {
            Text("When")
            // The icons need no header: the filter above names the tests.
            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
            Text("Winner")
            Text("Result")
            Text("Setup")
            Text("Took")
            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
        }
        .appFont(.secondary)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .frame(height: 34 * scale)
    }

    private func row(_ run: BenchmarkRun) -> some View {
        let report = run.destinationReport
        let isWeb = run.kind == .websiteTest
        let winner = isWeb ? report?.winner(among: run.results) : run.winner
        let extra = winner.flatMap { report?.summaries[$0.id] }?.averageExtra
        let result = isWeb ? extra.map { "+\(Format.ms($0)) ms" } : winner.map { "\(Format.ms($0.score)) ms" }
        return GridRow {
            Text(HistoryText.when(run.date)).fixedSize()
            Image(systemName: run.kind.screen.symbol)
                .foregroundStyle(.secondary)
                .help(run.kind.title)
                .accessibilityLabel(run.kind.title)
            Group {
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
                } else {
                    Text("No server answered").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(result ?? "\u{2013}")
                .appFont(.mono)
                .fontWeight(.semibold)
                .foregroundStyle(result == nil ? .secondary : .primary)
                .fixedSize()
            Text(HistoryText.setup(servers: run.results.count, websites: run.domains.count, rounds: isWeb ? nil : run.rounds))
                .appFont(.secondary)
                .lineLimit(2)
            Text(Format.duration(run.duration)).appFont(.secondary).fixedSize()
            HStack(spacing: 4) {
                Button("Open") {
                    engine.show(run)
                    show(run.kind.screen)
                }
                .disabled(engine.isBusy)
                .accessibilityLabel("Open \(run.kind.title) from \(HistoryText.when(run.date))")
                Button { pendingDelete = run.id } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Delete \(run.kind.title) from \(HistoryText.when(run.date))")
            }
            .fixedSize()
        }
        .monospacedDigit()
        .frame(minHeight: 52 * scale)
    }

    private func delete(_ id: BenchmarkRun.ID) {
        if engine.run?.id == id { engine.dismiss() }
        library.deleteRun(id)
    }
}
