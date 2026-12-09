// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

enum CSVExport {
    static let folderKey = "exportFolder"

    /// Where Export CSV opens: the folder chosen in Settings, else Downloads.
    static var folder: URL {
        if let path = UserDefaults.standard.string(forKey: folderKey), !path.isEmpty {
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    }

    static func resultsCSV(_ run: BenchmarkRun) -> String {
        let header = ["Rank", "Server", "Provider", "Address", "Protocol", "Score (ms)", "Average (ms)", "Median (ms)",
                      "95th (ms)", "Min (ms)", "Max (ms)", "Answered (%)", "Failed lookups"]
        let rows = run.ranked.enumerated().map { index, result in
            let stats = result.stats
            return [
                "\(index + 1)", result.name, result.provider, result.address, result.proto.shortTitle,
                number(result.score), number(stats.mean), number(stats.median), number(stats.p95),
                number(stats.minimum), number(stats.maximum), String(format: "%.2f", result.successRate * 100),
                "\(result.failures)",
            ]
        }
        return lines([header] + rows)
    }

    /// One row per website, one column per server (in rank order), each cell the mean answer time.
    static func perWebsiteCSV(_ run: BenchmarkRun) -> String {
        let servers = run.ranked
        let rows = run.domains.map { domain in
            [domain] + servers.map { $0.domainStats[domain]?.mean.map(number) ?? "" }
        }
        return lines([["Website"] + servers.map(\.name)] + rows)
    }

    /// One row per server, nearest choices first. Servers with nothing measured have empty cells.
    static func websiteTestCSV(_ run: BenchmarkRun) -> String {
        let header = ["Rank", "Server", "Provider", "Address", "Protocol", "Nearest websites", "Websites compared",
                      "Average extra (ms)", "Median connection (ms)"]
        let report = run.destinationReport
        let rows = (report?.ranked(run.results) ?? []).enumerated().map { index, result -> [String] in
            let summary = report?.summaries[result.id]
            let measured: [String] = [
                summary.map { "\($0.nearest)" } ?? "", summary.map { "\($0.websites)" } ?? "",
                summary.map { number($0.averageExtra) } ?? "", summary.map { number($0.medianTime) } ?? "",
            ]
            let identity: [String] = ["\(index + 1)", result.name, result.provider, result.address, result.proto.shortTitle]
            return identity + measured
        }
        return lines([header] + rows)
    }

    /// One row per website, one column per server (nearest choices first), each cell the connection time.
    static func connectionTimesCSV(_ run: BenchmarkRun) -> String {
        let report = run.destinationReport
        let servers = report?.ranked(run.results) ?? []
        let rows = run.domains.map { domain in
            [domain] + servers.map { report?.time($0.id, domain).map(number) ?? "" }
        }
        return lines([["Website"] + servers.map(\.name)] + rows)
    }

    private static func lines(_ rows: [[String]]) -> String {
        rows.map { $0.map(field).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    /// Empty for a server that never answered, whose time is infinite.
    private static func number(_ value: Double) -> String {
        value.isFinite ? String(format: "%.2f", value) : ""
    }

    private static func field(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
