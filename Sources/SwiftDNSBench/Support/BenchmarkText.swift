import Foundation

enum Format {
    static func ms(_ value: Double) -> String { String(format: "%.1f", value) }

    /// Whole milliseconds, for tight grids.
    static func ms0(_ value: Double) -> String { String(format: "%.0f", value) }

    /// "100%", and one decimal below 99.95% so a few lost lookups never show as 100.
    static func answered(_ rate: Double) -> String {
        let percent = rate * 100
        return percent >= 99.95 ? "100%" : String(format: "%.1f%%", percent)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return total < 60 ? "\(total) s" : "\(total / 60) min \(total % 60) s"
    }
}

enum WinnerText {
    static func copyLabel(for proto: DNSProtocol) -> String {
        switch proto {
        case .udp: "Copy IP Address"
        case .dot: "Copy Hostname"
        case .doh: "Copy URL"
        }
    }

    static func heroLine(winner: ServerResult, system: ServerResult?) -> String {
        guard let system, system.score.isFinite else { return "\(Format.ms(winner.score)) ms average" }
        if winner.isSystem { return "Your current DNS is the fastest" }
        return "\(Format.ms(system.score - winner.score)) ms faster than your current DNS"
    }

    /// The home screen's version of `heroLine`, for the best average across saved runs; nil without a system average.
    static func bestLine(best: ServerSpeed, system: ServerSpeed?) -> String? {
        guard let system else { return nil }
        if best.latest.isSystem { return "Your current DNS is the fastest" }
        return "\(Format.ms(system.average - best.average)) ms faster than your current DNS"
    }

    /// The Website Response Test's version of `heroLine`; `soFar` is for the running screen.
    static func webLine(_ summary: DestinationReport.Summary?, soFar: Bool = false) -> String {
        guard let summary else { return "Check your network connection" }
        let nearest = "Nearest on \(summary.nearest) of \(summary.websites) websites"
        let extra = "\(Format.ms(summary.averageExtra)) ms from the best on average"
        return soFar ? "\(nearest) so far \u{00B7} \(extra)" : "\(nearest), \(extra)"
    }
}

enum LookupEstimate {
    static func lookups(servers: Int, websites: Int, rounds: Int) -> Int { servers * websites * rounds }

    static func text(lookups: Int, parallelism: Int) -> String {
        phrase(seconds: lookupSeconds(lookups, parallelism))
    }

    /// The lookups plus about 0.1 s of connecting per website.
    static func webText(lookups: Int, parallelism: Int, websites: Int) -> String {
        phrase(seconds: lookupSeconds(lookups, parallelism) + Double(websites) * 0.1)
    }

    private static func lookupSeconds(_ lookups: Int, _ parallelism: Int) -> Double {
        Double(lookups) / Double(max(1, parallelism)) * 0.03
    }

    private static func phrase(seconds: Double) -> String {
        if seconds < 30 { return "under a minute" }
        let minutes = Int((seconds / 60).rounded())
        return minutes == 1 ? "about 1 minute" : "about \(minutes) minutes"
    }
}
