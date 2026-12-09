// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

struct LatencyStats: Sendable {
    let count: Int
    let mean: Double
    let median: Double
    let minimum: Double
    let maximum: Double
    let p95: Double
    let stdDev: Double

    init(_ values: [Double]) {
        self.init(sorted: values.sorted())
    }

    /// `sorted` must be in ascending order.
    init(sorted: [Double]) {
        count = sorted.count
        guard !sorted.isEmpty else {
            mean = .infinity
            median = .infinity
            minimum = .infinity
            maximum = .infinity
            p95 = .infinity
            stdDev = .infinity
            return
        }
        let average = sorted.reduce(0, +) / Double(sorted.count)
        mean = average
        median = Self.percentile(sorted, 0.5)
        minimum = sorted[0]
        maximum = sorted[sorted.count - 1]
        p95 = Self.percentile(sorted, 0.95)
        stdDev = sorted.count > 1
            ? (sorted.reduce(0) { $0 + ($1 - average) * ($1 - average) } / Double(sorted.count - 1)).squareRoot()
            : 0
    }

    /// Half-width of the 95% confidence interval for the mean ("12.4 ± 0.8 ms"); infinite below two samples.
    var marginOfError: Double {
        guard count > 1, stdDev.isFinite else { return .infinity }
        return Self.tCritical95(degreesOfFreedom: count - 1) * stdDev / Double(count).squareRoot()
    }

    /// Two-sided 95% critical value of Student's t: exact table up to 30 degrees of freedom, then the
    /// Cornish–Fisher expansion around 1.96 (within 0.001 of the exact value), which tends to 1.96 for large samples.
    static func tCritical95(degreesOfFreedom df: Int) -> Double {
        let table: [Double] = [
            12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228,
            2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086,
            2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042,
        ]
        guard df > table.count else { return table[Swift.max(df, 1) - 1] }
        let z = 1.959964
        let n = Double(df)
        return z + (z * z * z + z) / (4 * n) + (5 * pow(z, 5) + 16 * z * z * z + 3 * z) / (96 * n * n)
    }

    /// Linear-interpolated percentile of an already sorted array.
    static func percentile(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return .infinity }
        let position = p * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = Swift.min(lower + 1, sorted.count - 1)
        let weight = position - Double(lower)
        return sorted[lower] * (1 - weight) + sorted[upper] * weight
    }
}
