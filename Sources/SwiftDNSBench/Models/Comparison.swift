// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

/// The servers the Compare tab shows: up to five, one of them the baseline the others are measured against.
struct CompareChoice: Equatable {
    static let limit = 5

    var ids: [UUID]
    var baseline: UUID?

    /// Your current DNS if it answered, then the best other servers that did.
    static func suggested(for run: BenchmarkRun) -> [UUID] {
        let answered = run.ranked.filter { $0.successes > 0 }
        let current = answered.first(where: \.isSystem)
        return ([current].compactMap { $0 } + answered.filter { !$0.isSystem }).prefix(limit).map(\.id)
    }
}

/// How one server did against the baseline, and whether the difference is more than measurement noise.
struct ComparisonVerdict: Equatable {
    enum Kind { case faster, slower, same }

    /// Below this, a difference is too small to matter.
    static let smallChange = 0.03

    let kind: Kind
    /// How much less time than the baseline, as a share of the baseline's (negative when it takes more).
    let change: Double

    init?(_ result: ServerResult, against baseline: ServerResult) {
        let value = result.score
        let base = baseline.score
        guard result.successes > 0, baseline.successes > 0, value.isFinite, base.isFinite, base > 0 else { return nil }
        change = (base - value) / base
        if abs(change) < Self.smallChange {
            kind = .same
        } else if let welch = Statistics.welchPValue(result.stats, baseline.stats),
                  welch >= 0.05,
                  Statistics.fisherExactPValue(result.failures, of: result.attempts, baseline.failures, of: baseline.attempts) >= 0.05 {
            kind = .same
        } else {
            kind = value < base ? .faster : .slower
        }
    }

    /// "33% faster", "20% slower" or "About the same".
    var headline: String {
        let percent = Int((abs(change) * 100).rounded())
        return switch kind {
        case .same: "About the same"
        case .faster: "\(percent)% faster"
        case .slower: "\(percent)% slower"
        }
    }
}

extension BenchmarkRun {
    /// How many websites each of `servers` was fastest on, counting only websites at least two of them answered.
    func websiteWins(among servers: [ServerResult]) -> (wins: [UUID: Int], websites: Int) {
        var wins: [UUID: Int] = [:]
        var websites = 0
        for domain in domains {
            let times = servers.compactMap { server in server.domainStats[domain]?.mean.map { (server.id, $0) } }
            guard times.count >= 2, let fastest = times.min(by: { $0.1 < $1.1 }) else { continue }
            wins[fastest.0, default: 0] += 1
            websites += 1
        }
        return (wins, websites)
    }
}
