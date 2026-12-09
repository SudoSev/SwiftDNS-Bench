// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

enum TestKind: String, Codable, Sendable {
    case dnsBenchmark, websiteTest
}

struct BenchmarkRun: Identifiable, Codable, Sendable {
    var id = UUID()
    var date = Date()
    var duration: TimeInterval = 0
    var status: RunStatus = .running
    var rounds: Int
    var mode: TestMode
    var recordType: DNSRecordType
    var timeoutMs: Int
    var domains: [String]
    /// Nil in runs saved before there were two kinds of test.
    private var storedKind: TestKind?
    /// Set once the Website Response Test has connected to the addresses the answers gave.
    var destinationCheck: DestinationCheck?
    /// What each server measured, as saved.
    private var recorded: [ServerResult] = []

    /// Every stored property, with `recorded` saved as "results".
    private enum CodingKeys: String, CodingKey {
        case id, date, duration, status, rounds, mode, recordType, timeoutMs, domains, destinationCheck
        case storedKind = "kind"
        case recorded = "results"
    }

    init(rounds: Int, mode: TestMode, recordType: DNSRecordType, timeoutMs: Int, domains: [String], kind: TestKind = .dnsBenchmark) {
        storedKind = kind
        self.rounds = rounds
        self.mode = mode
        self.recordType = recordType
        self.timeoutMs = timeoutMs
        self.domains = domains
    }

    var kind: TestKind {
        get { storedKind ?? .dnsBenchmark }
        set { storedKind = newValue }
    }

    var destinationReport: DestinationReport? { destinationCheck == nil ? nil : DestinationReport(run: self) }

    /// Every server's results, each scored at the failure rate `FailureCharge` decides for it.
    var results: [ServerResult] { FailureCharge.apply(to: recorded) }

    mutating func add(_ result: ServerResult) {
        recorded.append(result)
    }

    mutating func record(_ sample: BenchmarkSample, at index: Int) {
        recorded[index].record(sample)
    }

    var totalLookups: Int { recorded.reduce(0) { $0 + $1.attempts } }
    var failedLookups: Int { recorded.reduce(0) { $0 + $1.failures } }
    var leftOutLookups: Int { recorded.reduce(0) { $0 + $1.leftOutLookups } }
    var systemResult: ServerResult? { results.first(where: \.isSystem) }

    /// Scores are computed once up front: each one sorts that server's lookups.
    var ranked: [ServerResult] {
        results.map { ($0, $0.score) }
            .sorted { a, b in
                if a.1 == b.1 { return a.0.name.localizedStandardCompare(b.0.name) == .orderedAscending }
                return a.1 < b.1
            }
            .map(\.0)
    }

    var winner: ServerResult? {
        ranked.first { $0.successes > 0 }
    }
}
