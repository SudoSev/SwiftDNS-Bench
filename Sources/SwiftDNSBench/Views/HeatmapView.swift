// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import SwiftUI

/// Websites down, servers across: each cell is `value` for that server and website, in ms. `.infinity` means no answer
/// (a red cell); nil means nothing to show. The lowest value in a row gets an outline, explained by `outlineLabel`.
struct HeatmapView: View {
    let servers: [ServerResult]
    let domains: [String]
    let value: (ServerResult, String) -> Double?
    let outlineLabel: String
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var colorScheme
    /// Server columns that fit. Kept instead of the width so a resize redraws only when a column comes or goes.
    @State private var fit = 1
    @State private var page = 0

    private enum Layout {
        static let nameColumn: CGFloat = 200
        static let cellWidth: CGFloat = 56
        static let cellHeight: CGFloat = 30
        static let gap: CGFloat = 2
        static let padding: CGFloat = 28
    }

    var body: some View {
        let scaleOfColour = HeatScale(values: servers.flatMap { server in domains.compactMap { value(server, $0) } })
        let pages = max(1, (servers.count + fit - 1) / fit)
        let current = min(page, pages - 1)
        let visible = Array(servers.dropFirst(current * fit).prefix(fit))
        VStack(alignment: .leading, spacing: 0) {
            if pages > 1 {
                pager(page: current, pages: pages, fit: fit, total: servers.count)
            }
            header(visible)
            legend(scaleOfColour)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(domains, id: \.self) { domain in
                        row(domain, servers: visible, all: servers, colours: scaleOfColour)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Heatmap of answer times in milliseconds, websites by server")
        .padding(.horizontal, Layout.padding)
        .padding(.top, 8)
        .onGeometryChange(for: Int.self) { [scale] proxy in
            let width = proxy.size.width - 2 * Layout.padding - (Layout.nameColumn + Layout.gap) * scale
            return max(1, Int(width / ((Layout.cellWidth + Layout.gap) * scale)))
        } action: { fit = $0 }
    }

    private func pager(page: Int, pages: Int, fit: Int, total: Int) -> some View {
        let first = page * fit + 1
        let last = min(total, first + fit - 1)
        return HStack(spacing: 6) {
            Spacer()
            Text("Servers \(first)-\(last) of \(total)")
                .appFont(.secondary)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button { self.page = page - 1 } label: { Image(systemName: "chevron.left") }
                .disabled(page == 0)
                .accessibilityLabel("Previous servers")
            Button { self.page = page + 1 } label: { Image(systemName: "chevron.right") }
                .disabled(page == pages - 1)
                .accessibilityLabel("Next servers")
        }
        .buttonStyle(.borderless)
        .padding(.bottom, 4)
    }

    private func header(_ servers: [ServerResult]) -> some View {
        HStack(alignment: .bottom, spacing: Layout.gap * scale) {
            Text("Website")
                .appFont(.secondary)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .frame(width: Layout.nameColumn * scale, alignment: .leading)
            ForEach(servers) { server in
                VStack(spacing: 3) {
                    Avatar(name: server.avatarName, colorHex: server.colorHex, size: 22)
                    // Two lines: many servers share a provider, so one line shows "Cloudfla..." four times.
                    Text(server.name)
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(height: 28 * scale, alignment: .top)
                }
                .frame(width: Layout.cellWidth * scale)
                .help(server.name)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func legend(_ colours: HeatScale) -> some View {
        let dark = colorScheme == .dark
        let fills = HeatPalette.fills(dark: dark)
        let edges = colours.edges
        return HStack(spacing: 14) {
            HStack(spacing: Layout.gap) {
                ForEach(fills.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 2).fill(fills[index]).frame(width: 28 * scale, height: 10 * scale)
                            .accessibilityHidden(true)
                        Text(index == fills.count - 1 ? "\u{2265}\(Format.ms0(edges[index]))" : Format.ms0(edges[index]))
                            .font(.system(size: 11 * scale))
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                }
                Text("ms").font(.system(size: 11 * scale)).foregroundStyle(.secondary).padding(.leading, 4)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Colour scale")
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(Color.primary, lineWidth: 2)
                    .frame(width: 22 * scale, height: 12 * scale)
                    .accessibilityHidden(true)
                Text(outlineLabel).font(.system(size: 11 * scale)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
    }

    private func row(_ domain: String, servers: [ServerResult], all: [ServerResult], colours: HeatScale) -> some View {
        let best = all.compactMap { value($0, domain) }.min()
        return HStack(spacing: Layout.gap * scale) {
            Text(domain)
                .font(.system(size: 13 * scale))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: Layout.nameColumn * scale, alignment: .leading)
            ForEach(servers) { server in
                let time = value(server, domain)
                cell(time, colours: colours, isBest: time != nil && time == best)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(domain), \(server.name)")
                    .accessibilityValue(Self.spoken(time, isBest: time != nil && time == best, outline: outlineLabel))
            }
            Spacer(minLength: 0)
        }
        .drawingGroup() // one drawing per row instead of a native view per cell
        .padding(.vertical, Layout.gap / 2)
    }

    private static func spoken(_ time: Double?, isBest: Bool, outline: String) -> String {
        guard let time else { return "No data" }
        guard time.isFinite else { return "No answer" }
        return "\(Format.ms0(time)) ms" + (isBest ? ", \(outline)" : "")
    }

    @ViewBuilder
    private func cell(_ time: Double?, colours: HeatScale, isBest: Bool) -> some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: 4)
        Group {
            if let time, time.isFinite {
                let bucket = colours.bucket(time)
                let ink = HeatPalette.inks(dark: dark)[bucket]
                Text(Format.ms0(time))
                    .font(.system(size: 13 * scale, weight: .semibold).monospacedDigit())
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(HeatPalette.fills(dark: dark)[bucket], in: shape)
                    .overlay { if isBest { shape.strokeBorder(ink, lineWidth: 2) } }
            } else if time != nil {
                Image(systemName: "xmark")
                    .font(.system(size: 10 * scale, weight: .bold))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.red.opacity(dark ? 0.22 : 0.14), in: shape)
                    .accessibilityLabel("No answer")
            } else {
                shape.fill(Color.primary.opacity(0.04))
            }
        }
        .frame(width: Layout.cellWidth * scale, height: Layout.cellHeight * scale)
    }
}

extension HeatmapView {
    /// The benchmark's heatmap: each server's mean answer time.
    init(run: BenchmarkRun) {
        self.init(
            servers: run.ranked.filter { $0.successes > 0 }, domains: run.domains,
            value: { server, domain in
                let stat = server.domainStats[domain]
                return stat?.mean ?? ((stat?.failures ?? 0) > 0 ? .infinity : nil)
            },
            outlineLabel: "Fastest in row"
        )
    }
}

/// Maps a time to one of eight colour steps on a log scale, from the fast to the slow end of this run's websites.
struct HeatScale {
    static let steps = 8
    let low: Double
    let high: Double

    init(values: [Double]) {
        let sorted = values.filter(\.isFinite).sorted()
        let p5 = sorted.isEmpty ? 20 : LatencyStats.percentile(sorted, 0.05)
        let p95 = sorted.isEmpty ? 500 : LatencyStats.percentile(sorted, 0.95)
        // Floor at 5 ms: a cached router answers in under a millisecond and would stretch the scale.
        low = Self.nice(max(p5, 5), up: false)
        high = max(Self.nice(max(p95, low), up: true), low * 2)
    }

    func bucket(_ ms: Double) -> Int {
        let position = log(max(ms, low) / low) / log(high / low)
        return min(Int(min(max(position, 0), 1) * Double(Self.steps)), Self.steps - 1)
    }

    /// Where each step starts, in ms.
    var edges: [Double] {
        (0..<Self.steps).map { low * pow(high / low, Double($0) / Double(Self.steps)) }
    }

    static func nice(_ value: Double, up: Bool) -> Double {
        let power = pow(10, floor(log10(value)))
        let ladder = [1, 1.5, 2, 3, 5, 7, 10].map { $0 * power }
        return up ? (ladder.first { $0 >= value } ?? 10 * power) : (ladder.last { $0 <= value } ?? power)
    }
}

/// Light colours step from pale green to deep red; dark ones from deep green to bright red, so the order reads
/// without colour too.
enum HeatPalette {
    static let lightFills = ["#E8F5EC", "#D2EBD8", "#D6E5A8", "#EED38A", "#EFB173", "#E58858", "#C64B3C", "#A8283A"].map(Color.init(hex:))
    static let darkFills = ["#22382B", "#28503A", "#4C5A28", "#6E5A20", "#8A541F", "#A3472A", "#B93A30", "#D3343E"].map(Color.init(hex:))

    static func fills(dark: Bool) -> [Color] { dark ? darkFills : lightFills }

    /// Text colour per step, chosen for at least 4.3:1 contrast.
    static func inks(dark: Bool) -> [Color] {
        dark ? Array(repeating: Color.white.opacity(0.95), count: 8)
            : (0..<8).map { $0 >= 6 ? Color.white : Color.black.opacity(0.85) }
    }
}
