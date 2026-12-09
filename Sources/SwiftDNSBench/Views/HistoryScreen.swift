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

    /// "42 servers, 100 websites, 3 rounds"
    static func setup(servers: Int, websites: Int, rounds: Int) -> String {
        "\(count(servers, "server")), \(count(websites, "website")), \(count(rounds, "round"))"
    }

    private static func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }
}

struct HistoryScreen: View {
    /// Switches the rail to another screen.
    let show: (Screen) -> Void
    @Environment(DNSBenchmarkEngine.self) private var engine
    @Environment(LibraryStore.self) private var library
    @Environment(\.textScale) private var scale
    @State private var pendingDelete: BenchmarkRun.ID?

    // Minimum widths fit a 960 pt window at Extra Large text; the rest is shared out up to the maximums.
    // The Test column and filter pills from the mock come back with Website Tests in Phase 7.
    private enum Column {
        static let minWhen: CGFloat = 100
        static let maxWhen: CGFloat = 130
        static let minWinner: CGFloat = 130
        static let result: CGFloat = 80
        static let minSetup: CGFloat = 110
        static let maxSetup: CGFloat = 250
        static let minTook: CGFloat = 60
        static let maxTook: CGFloat = 100
        static let actions: CGFloat = 84
        static let spacing: CGFloat = 12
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
                Text("\(library.runs.count) of \(LibraryStore.runLimit) runs kept")
                    .appFont(.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                header
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(library.runs) { row($0) }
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
            Text("When").frame(minWidth: Column.minWhen * scale, maxWidth: Column.maxWhen * scale, alignment: .leading)
            Text("Winner").frame(minWidth: Column.minWinner * scale, maxWidth: .infinity, alignment: .leading)
            Text("Result").frame(width: Column.result * scale, alignment: .leading)
            Text("Setup").frame(minWidth: Column.minSetup * scale, maxWidth: Column.maxSetup * scale, alignment: .leading)
            Text("Took").frame(minWidth: Column.minTook * scale, maxWidth: Column.maxTook * scale, alignment: .leading)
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
        let winner = run.winner
        let busy = engine.phase == .warmingUp || engine.phase == .running || engine.phase == .connecting
        return HStack(spacing: Column.spacing) {
            Text(HistoryText.when(run.date)).frame(minWidth: Column.minWhen * scale, maxWidth: Column.maxWhen * scale, alignment: .leading)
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
                Text("\(Format.ms(winner.score)) ms")
                    .appFont(.mono)
                    .fontWeight(.semibold)
                    .frame(width: Column.result * scale, alignment: .leading)
            } else {
                Text("No server answered")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: Column.minWinner * scale, maxWidth: .infinity, alignment: .leading)
                Text("\u{2013}").foregroundStyle(.secondary).frame(width: Column.result * scale, alignment: .leading)
            }
            Text(HistoryText.setup(servers: run.results.count, websites: run.domains.count, rounds: run.rounds))
                .appFont(.secondary)
                .lineLimit(2)
                .frame(minWidth: Column.minSetup * scale, maxWidth: Column.maxSetup * scale, alignment: .leading)
            Text(Format.duration(run.duration)).appFont(.secondary)
                .frame(minWidth: Column.minTook * scale, maxWidth: Column.maxTook * scale, alignment: .leading)
            HStack(spacing: 4) {
                Button("Open") {
                    engine.show(run)
                    show(.benchmark)
                }
                .disabled(busy)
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
