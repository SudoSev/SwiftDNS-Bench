// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import SwiftUI

struct CompareView: View {
    let run: BenchmarkRun
    /// Nil shows the suggested servers; lives in the parent so the choice survives switching tabs.
    @Binding var choice: CompareChoice?
    @Environment(\.textScale) private var scale

    private enum Column {
        static let server: CGFloat = 200
        static let minPlot: CGFloat = 160
        static let score: CGFloat = 90
        static let verdict: CGFloat = 110
        static let fastest: CGFloat = 100
        static let spacing: CGFloat = 12
    }

    var body: some View {
        let answered = run.ranked.filter { $0.successes > 0 }
        if answered.count < 2 {
            Text("Needs at least two servers with answers.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let current = choice ?? CompareChoice(ids: CompareChoice.suggested(for: run))
            let servers = answered.filter { current.ids.contains($0.id) }
            let baseline = servers.first { $0.id == current.baseline } ?? servers.first(where: \.isSystem) ?? servers.first
            VStack(alignment: .leading, spacing: 0) {
                chooser(servers: servers, others: answered.filter { !current.ids.contains($0.id) }, baseline: baseline, current: current)
                table(servers, baseline: baseline)
            }
            .padding(.horizontal, 28)
            .padding(.top, 14)
        }
    }

    private func chooser(servers: [ServerResult], others: [ServerResult], baseline: ServerResult?, current: CompareChoice) -> some View {
        HStack(spacing: 10) {
            Text("Baseline").foregroundStyle(.secondary)
            Menu(baseline?.name ?? "None") {
                ForEach(servers) { server in
                    Button(server.name) { choice = CompareChoice(ids: current.ids, baseline: server.id) }
                }
            }
            .fixedSize()
            .accessibilityLabel("Baseline server")
            ForEach(servers) { server in
                chip(server, isBaseline: server.id == baseline?.id) {
                    choice = CompareChoice(
                        ids: current.ids.filter { $0 != server.id },
                        baseline: current.baseline == server.id ? nil : current.baseline
                    )
                }
            }
            Spacer(minLength: 0)
            Menu("Add server") {
                ForEach(others) { server in
                    Button(server.name) { choice = CompareChoice(ids: current.ids + [server.id], baseline: current.baseline) }
                }
            }
            .fixedSize()
            .disabled(current.ids.count >= CompareChoice.limit || others.isEmpty)
        }
        .padding(.bottom, 12)
    }

    private func chip(_ server: ServerResult, isBaseline: Bool, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            Avatar(name: server.avatarName, colorHex: server.colorHex, size: 20)
            Text(server.name).appFont(.secondary).lineLimit(1)
            if !isBaseline {
                Button(action: remove) { Image(systemName: "xmark").font(.system(size: 10 * scale, weight: .bold)) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Remove \(server.name)")
            }
        }
        .padding(.vertical, 4)
        .padding(.leading, 6)
        .padding(.trailing, isBaseline ? 10 : 8)
        .background(Palette.raised, in: Capsule())
    }

    private func table(_ servers: [ServerResult], baseline: ServerResult?) -> some View {
        let axisMax = Self.axisMax(servers.map { $0.stats.p95 })
        let wins = run.websiteWins(among: servers)
        return VStack(spacing: 0) {
            HStack(spacing: Column.spacing) {
                Text("Server").frame(minWidth: Column.server * scale, maxWidth: Column.server * 1.4 * scale, alignment: .leading)
                axis(axisMax).frame(minWidth: Column.minPlot * scale, maxWidth: .infinity)
                Text("Score").frame(width: Column.score * scale, alignment: .trailing)
                Text("Verdict").frame(width: Column.verdict * scale, alignment: .leading)
                Text("Fastest on").frame(width: Column.fastest * scale, alignment: .trailing)
            }
            .appFont(.secondary)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .frame(height: 34 * scale)
            .overlay(alignment: .bottom) { Divider() }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(servers) { server in
                        row(server, baseline: baseline, axisMax: axisMax, wins: wins)
                    }
                    Text("Dot: median \u{00B7} Line: up to the 95th percentile \u{00B7} Dashed line: baseline median")
                        .appFont(.secondary)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Server comparison, median and 95th percentile in milliseconds")
    }

    private func axis(_ axisMax: Double) -> some View {
        let step = Self.tickStep(axisMax)
        return GeometryReader { geo in
            ForEach(Array(stride(from: 0.0, through: axisMax, by: step)), id: \.self) { tick in
                Text(Format.ms0(tick))
                    .font(.system(size: 11 * scale).monospacedDigit())
                    .fixedSize()
                    .position(x: min(max(geo.size.width * tick / axisMax, 8), geo.size.width - 8), y: geo.size.height / 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func row(_ server: ServerResult, baseline: ServerResult?, axisMax: Double, wins: (wins: [UUID: Int], websites: Int)) -> some View {
        let stats = server.stats
        let isBaseline = server.id == baseline?.id
        let verdict = baseline.flatMap { isBaseline ? nil : ComparisonVerdict(server, against: $0) }
        return HStack(spacing: Column.spacing) {
            HStack(spacing: 10) {
                Avatar(name: server.avatarName, colorHex: server.colorHex, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(server.name).fontWeight(.semibold).lineLimit(1)
                    Text(server.shortAddress)
                        .appFont(.mono)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .frame(minWidth: Column.server * scale, maxWidth: Column.server * 1.4 * scale, alignment: .leading)
            RangePlot(median: stats.median, p95: stats.p95, baselineMedian: baseline?.stats.median, axisMax: axisMax, color: server.color)
                .frame(minWidth: Column.minPlot * scale, maxWidth: .infinity)
            Text("\(Format.ms(server.score)) ms").fontWeight(.semibold).frame(width: Column.score * scale, alignment: .trailing)
            verdictText(verdict, isBaseline: isBaseline).frame(width: Column.verdict * scale, alignment: .leading)
            (Text(wins.websites == 0 ? "\u{2013}" : "\(wins.wins[server.id] ?? 0)").fontWeight(.bold)
                + Text(wins.websites == 0 ? "" : " of \(wins.websites)").foregroundStyle(.secondary))
                .frame(width: Column.fastest * scale, alignment: .trailing)
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(height: 56 * scale)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func verdictText(_ verdict: ComparisonVerdict?, isBaseline: Bool) -> some View {
        if let verdict {
            let color: Color = switch verdict.kind {
            case .faster: .green
            case .slower: .orange
            case .same: .secondary
            }
            Text(verdict.headline).foregroundStyle(color)
        } else {
            Text(isBaseline ? "Baseline" : "").foregroundStyle(.secondary)
        }
    }

    /// The end of the plot axis: the largest value, rounded up to the next tick.
    private static func axisMax(_ values: [Double]) -> Double {
        let top = values.filter(\.isFinite).max() ?? 1
        let step = tickStep(top)
        return max(step, (top / step).rounded(.up) * step)
    }

    /// A 1, 2 or 5 times a power of ten that gives about five ticks.
    private static func tickStep(_ top: Double) -> Double {
        let rough = max(top, 1) / 5
        let power = pow(10, floor(log10(rough)))
        return [1.0, 2, 5, 10].map { $0 * power }.first { $0 >= rough } ?? 10 * power
    }
}

/// A dot at the median, a line from it to the 95th percentile, and a dashed line at the baseline's median.
private struct RangePlot: View {
    let median: Double
    let p95: Double
    let baselineMedian: Double?
    let axisMax: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let x = { (value: Double) in geo.size.width * min(max(value / axisMax, 0), 1) }
            ZStack(alignment: .leading) {
                if let baselineMedian {
                    Path { path in
                        path.move(to: CGPoint(x: x(baselineMedian), y: 0))
                        path.addLine(to: CGPoint(x: x(baselineMedian), y: geo.size.height))
                    }
                    .stroke(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                Capsule()
                    .fill(color.opacity(0.5))
                    .frame(width: max(0, x(p95) - x(median)), height: 3)
                    .offset(x: x(median))
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .offset(x: x(median) - 5)
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityElement()
        .accessibilityLabel("Median \(Format.ms(median)) ms, 95th percentile \(Format.ms(p95)) ms")
    }
}
