// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Charts
import SwiftUI

struct ChartsView: View {
    let run: BenchmarkRun

    var body: some View {
        let answered = run.ranked.filter { $0.successes > 0 }
        let labels = Labels(answered)
        let incomplete = answered.filter { $0.failures > 0 }
        ScrollView {
            VStack(spacing: 16) {
                ChartCard(title: "Score by server") { ScoreChart(results: answered, labels: labels) }
                ChartCard(title: "Consistency") { ConsistencyChart(results: answered, labels: labels) }
                if run.rounds > 1 {
                    ChartCard(title: "Score by round") { RoundChart(results: Array(answered.prefix(5)), labels: labels) }
                }
                if !incomplete.isEmpty {
                    ChartCard(title: "Answered") { AnsweredChart(results: incomplete, labels: labels) }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        }
    }
}

/// One axis label per server: the name, with the address added when two servers share a name.
private struct Labels {
    private let byID: [UUID: String]

    init(_ results: [ServerResult]) {
        let counts = Dictionary(results.map { ($0.name, 1) }, uniquingKeysWith: +)
        byID = Dictionary(uniqueKeysWithValues: results.map {
            ($0.id, counts[$0.name, default: 1] > 1 ? "\($0.name) (\($0.shortAddress))" : $0.name)
        })
    }

    subscript(_ result: ServerResult) -> String { byID[result.id] ?? result.name }
}

private struct ChartCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).appFont(.lede).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 16))
    }
}

private extension View {
    /// Room for every server at about 22 pt each, plus the axis.
    func serverRows(_ count: Int, scale: CGFloat) -> some View {
        frame(height: (CGFloat(count) * 22 + 36) * scale)
    }

    func serverAxis(scale: CGFloat) -> some View {
        // Explicit preset: the automatic one draws the names inside the plot, over the bars.
        chartYAxis { AxisMarks(preset: .aligned, position: .leading) { _ in AxisValueLabel().font(.system(size: 12 * scale)) } }
    }
}

private struct ScoreChart: View {
    let results: [ServerResult]
    let labels: Labels
    @Environment(\.textScale) private var scale

    var body: some View {
        // The same cap as the leaderboard bars: a very slow server doesn't squash the rest.
        let cap = ScoreBar.fullWidthScore(results)
        Chart(results) { result in
            let capped = result.score > cap
            BarMark(x: .value("Score", min(result.score, cap)), y: .value("Server", labels[result]))
                .foregroundStyle(result.color)
                .cornerRadius(4)
                .accessibilityLabel(labels[result])
                .accessibilityValue("\(Format.ms(result.score)) ms")
                .annotation(position: capped ? .overlay : .trailing, alignment: capped ? .trailing : .leading, spacing: 6) {
                    Text("\(Format.ms(result.score)) ms")
                        .font(.system(size: 12 * scale, weight: capped ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(capped ? Color.white : Color.secondary)
                        .padding(.trailing, capped ? 6 : 0)
                }
        }
        .chartXScale(domain: 0...cap)
        .chartXAxisLabel("ms")
        .accessibilityLabel("Score by server in milliseconds, shorter is faster")
        .serverAxis(scale: scale)
        .serverRows(results.count, scale: scale)
    }
}

private struct ConsistencyChart: View {
    let results: [ServerResult]
    let labels: Labels
    @Environment(\.textScale) private var scale

    var body: some View {
        // As on the score chart, one very slow server must not squash the rest: lines stop at the edge.
        let p95s = results.map(\.stats.p95)
        let cap = min(p95s.max() ?? 1, (p95s.min() ?? 1) * 3)
        Chart(results) { result in
            let stats = result.stats
            RuleMark(xStart: .value("Median", min(stats.median, cap)), xEnd: .value("95th percentile", min(stats.p95, cap)), y: .value("Server", labels[result]))
                .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                .foregroundStyle(result.color.opacity(0.5))
                .accessibilityHidden(true)
            PointMark(x: .value("Median", min(stats.median, cap)), y: .value("Server", labels[result]))
                .foregroundStyle(result.color)
                .symbolSize(70)
                .accessibilityLabel(labels[result])
                .accessibilityValue("Median \(Format.ms(stats.median)) ms, 95th percentile \(Format.ms(stats.p95)) ms")
        }
        .chartXScale(domain: 0...cap)
        .chartXAxisLabel("ms")
        .accessibilityLabel("Median and 95th percentile answer time by server, in milliseconds")
        .serverAxis(scale: scale)
        .serverRows(results.count, scale: scale)
    }
}

private struct RoundChart: View {
    let results: [ServerResult]
    let labels: Labels
    @Environment(\.textScale) private var scale

    private struct Point: Identifiable {
        let label: String
        let round: Int
        let mean: Double
        var id: String { "\(label)-\(round)" }
    }

    var body: some View {
        let points = results.flatMap { result in
            result.roundStats.enumerated().compactMap { index, bucket in
                bucket.mean.map { Point(label: labels[result], round: index + 1, mean: $0) }
            }
        }
        Chart(points) { point in
            // Rounds as categories, so the last one gets its label instead of sitting on the edge.
            LineMark(x: .value("Round", "\(point.round)"), y: .value("Mean", point.mean), series: .value("Server", point.label))
                .foregroundStyle(by: .value("Server", point.label))
                .symbol(by: .value("Server", point.label)) // providers share colours, so shapes tell them apart
                .symbolSize(30)
                .accessibilityLabel(point.label)
                .accessibilityValue("Round \(point.round), \(Format.ms(point.mean)) ms")
        }
        .chartForegroundStyleScale(domain: results.map { labels[$0] }, range: results.map(\.color))
        .chartXAxisLabel("Round")
        .chartYAxisLabel("ms")
        .chartLegend(position: .bottom, alignment: .leading)
        .accessibilityLabel("Mean answer time per round for the fastest servers, in milliseconds")
        .frame(height: 240 * scale)
    }
}

private struct AnsweredChart: View {
    let results: [ServerResult]
    let labels: Labels
    @Environment(\.textScale) private var scale

    var body: some View {
        Chart(results) { result in
            BarMark(x: .value("Answered", result.successRate * 100), y: .value("Server", labels[result]))
                .foregroundStyle(result.color)
                .cornerRadius(4)
                .accessibilityLabel(labels[result])
                .accessibilityValue(Format.answered(result.successRate))
                .annotation(position: .trailing, spacing: 6) {
                    Text(Format.answered(result.successRate))
                        .font(.system(size: 12 * scale).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
        }
        .chartXScale(domain: 0...100)
        .chartXAxisLabel("% of lookups answered")
        .accessibilityLabel("Share of lookups answered by server")
        .serverAxis(scale: scale)
        .serverRows(results.count, scale: scale)
    }
}
