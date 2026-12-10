// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

enum RunStatus: String, Codable, Sendable {
    case running, completed, cancelled
}

/// Running totals for one bucket of lookups (one website, or one round).
struct BucketStat: Codable, Hashable, Sendable {
    var sum: Double = 0
    var successes = 0
    var failures = 0

    var attempts: Int { successes + failures }
    var mean: Double? { successes > 0 ? sum / Double(successes) : nil }

    mutating func add(_ result: ProbeResult) {
        if result.status.isSuccess {
            sum += result.latencyMs
            successes += 1
        } else {
            failures += 1
        }
    }
}

struct ServerResult: Identifiable, Codable, Sendable {
    var id: UUID
    var name: String
    var provider: String
    var address: String
    var proto: DNSProtocol
    var colorHex: String?
    var isSystem: Bool
    private(set) var timeoutMs: Int
    /// Response times of every answered lookup, in milliseconds.
    private(set) var latencies: [Double] = []
    var nxdomain = 0
    private(set) var timeouts = 0
    private(set) var serverErrors = 0
    private(set) var networkErrors = 0
    var lastError: String?
    var domainStats: [String: BucketStat] = [:]
    var roundStats: [BucketStat] = []
    /// Lookups per website that count neither way (see `BenchmarkCore.isLeftOut`). Nil until there is one.
    private(set) var leftOut: [String: Int]?
    /// Per website, the first address of each answer: up to three different ones, as answers can rotate. Nil when the
    /// test didn't keep them (Uncached mode or record types without addresses).
    private(set) var destinations: [String: [String]]?
    /// The failure rate the score charges, set by the run (see `FailureCharge`); nil charges the server's own.
    var chargedFailureRate: Double?

    /// Every stored property except the ones the run sets, so saved files stay exactly as they were.
    private enum CodingKeys: String, CodingKey {
        case id, name, provider, address, proto, colorHex, isSystem, timeoutMs, latencies, nxdomain, timeouts,
             serverErrors, networkErrors, lastError, domainStats, roundStats, leftOut, destinations
    }

    init(server: DNSServer, address: String, timeoutMs: Int) {
        id = server.id
        name = server.name
        provider = server.provider
        self.address = address
        proto = server.proto
        colorHex = server.colorHex
        isSystem = server.isSystem
        self.timeoutMs = timeoutMs
    }

    mutating func record(_ sample: BenchmarkSample) {
        if sample.isLeftOut { return leaveOut(sample.domain) }
        let result = sample.result
        switch result.status {
        case .ok:
            latencies.append(result.latencyMs)
        case .nxdomain:
            latencies.append(result.latencyMs)
            nxdomain += 1
        case .timeout:
            timeouts += 1
        case .serverError:
            serverErrors += 1
            lastError = result.detail ?? "Server error"
        case .networkError:
            networkErrors += 1
            lastError = result.detail ?? "Network error"
        case .cancelled:
            return
        }
        domainStats[sample.domain, default: BucketStat()].add(result)
        while roundStats.count < sample.round { roundStats.append(BucketStat()) }
        roundStats[sample.round - 1].add(result)
        keepDestination(of: sample)
    }

    private mutating func keepDestination(of sample: BenchmarkSample) {
        guard let address = sample.addresses.first else { return }
        var kept = destinations ?? [:]
        var addresses = kept[sample.domain] ?? []
        guard !addresses.contains(address), addresses.count < 3 else { return }
        addresses.append(address)
        kept[sample.domain] = addresses
        destinations = kept
    }

    private mutating func leaveOut(_ domain: String) {
        var counts = leftOut ?? [:]
        counts[domain, default: 0] += 1
        leftOut = counts
    }

    var leftOutLookups: Int { leftOut?.values.reduce(0, +) ?? 0 }

    var successes: Int { latencies.count }
    var failures: Int { timeouts + serverErrors + networkErrors }
    var attempts: Int { successes + failures }
    var successRate: Double { attempts == 0 ? 0 : Double(successes) / Double(attempts) }
    var stats: LatencyStats { LatencyStats(latencies) }

    var failureRate: Double { attempts == 0 ? 0 : Double(failures) / Double(attempts) }

    /// Average time per lookup, with failed lookups counted as a full timeout at the rate the run charges.
    var score: Double {
        guard successes > 0 else { return .infinity }
        let rate = chargedFailureRate ?? failureRate
        // The mean alone: `stats` sorts every lookup, and views read the score many times per frame.
        let mean = latencies.reduce(0, +) / Double(successes)
        return (1 - rate) * mean + rate * Double(timeoutMs)
    }

    var shortAddress: String { proto == .doh ? (URL(string: address)?.host ?? address) : address }

    var failureSummary: String {
        if let lastError { return lastError }
        if timeouts > 0 { return "No answer (timed out)" }
        return "No answers"
    }
}
