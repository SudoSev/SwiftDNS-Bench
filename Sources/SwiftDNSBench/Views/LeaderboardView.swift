import SwiftUI

struct LeaderboardView: View {
    let run: BenchmarkRun
    @Environment(\.textScale) private var scale

    private enum Column {
        static let rank: CGFloat = 44
        static let address: CGFloat = 170
        /// Address and bar give way first when text is large, so every column stays visible.
        static let minAddress: CGFloat = 110
        static let minBar: CGFloat = 60
        static let type: CGFloat = 56
        static let score: CGFloat = 84
        static let median: CGFloat = 70
        static let p95: CGFloat = 70
        static let answered: CGFloat = 76
        static let spacing: CGFloat = 12
        /// The four number columns and the gaps between them.
        static let numbers = score + median + p95 + answered + 3 * spacing
    }

    var body: some View {
        let ranked = run.ranked
        let slowest = ScoreBar.fullWidthScore(ranked)
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(ranked.enumerated()), id: \.element.id) { index, result in
                        row(result, rank: index + 1, slowest: slowest)
                    }
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 8)
    }

    private var header: some View {
        HStack(spacing: Column.spacing) {
            Text("Rank").frame(width: Column.rank * scale, alignment: .leading)
            Text("Server").frame(minWidth: 150 * scale, maxWidth: .infinity, alignment: .leading)
            Text("Address").frame(minWidth: Column.minAddress * scale, maxWidth: Column.address * scale, alignment: .leading)
            Text("Type").frame(width: Column.type * scale, alignment: .leading)
            Text("Score, shorter is faster").frame(minWidth: Column.minBar * scale, maxWidth: .infinity, alignment: .leading).lineLimit(1)
            Text("Score").frame(width: Column.score * scale, alignment: .trailing)
            Text("Median").frame(width: Column.median * scale, alignment: .trailing)
            Text("95th").frame(width: Column.p95 * scale, alignment: .trailing)
            Text("Answered").frame(width: Column.answered * scale, alignment: .trailing)
        }
        .appFont(.secondary)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 34 * scale)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func row(_ result: ServerResult, rank: Int, slowest: Double) -> some View {
        let answered = result.successes > 0
        let stats = result.stats
        return HStack(spacing: Column.spacing) {
            Text("\(rank)").foregroundStyle(.secondary).frame(width: Column.rank * scale, alignment: .leading)
            HStack(spacing: 10) {
                Avatar(name: result.provider.isEmpty ? result.name : result.provider, colorHex: result.colorHex, size: 28)
                Text(result.name).fontWeight(rank == 1 && answered ? .semibold : .regular).lineLimit(1)
                if result.isSystem { YourDNSBadge() }
            }
            .frame(minWidth: 150 * scale, maxWidth: .infinity, alignment: .leading)
            Text(result.shortAddress)
                .appFont(.mono)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(minWidth: Column.minAddress * scale, maxWidth: Column.address * scale, alignment: .leading)
            ProtocolBadge(proto: result.proto).frame(width: Column.type * scale, alignment: .leading)
            if answered {
                ScoreBar(fraction: result.score / slowest, colorHex: result.colorHex)
                    .frame(minWidth: Column.minBar * scale, maxWidth: .infinity)
                Text("\(Format.ms(result.score)) ms").fontWeight(.semibold).frame(width: Column.score * scale, alignment: .trailing)
                Text(Format.ms(stats.median)).frame(width: Column.median * scale, alignment: .trailing)
                Text(Format.ms(stats.p95)).frame(width: Column.p95 * scale, alignment: .trailing)
                Text(Format.answered(result.successRate)).frame(width: Column.answered * scale, alignment: .trailing)
            } else {
                Color.clear.frame(minWidth: Column.minBar * scale, maxWidth: .infinity)
                Text("No answers")
                    .foregroundStyle(.secondary)
                    .frame(width: Column.numbers * scale, alignment: .trailing)
                    .help(result.failureSummary)
            }
        }
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(height: 44 * scale)
        .background(result.isSystem ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .combine)
    }
}
