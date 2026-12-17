// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

enum TestMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case realWorld, cached, uncached

    var id: String { rawValue }

    var title: String {
        switch self {
        case .realWorld: "Real-world"
        case .cached: "Cached"
        case .uncached: "Uncached"
        }
    }
}

extension DNSRecordType {
    /// Answers to these lookups are addresses you could connect to.
    var carriesAddresses: Bool { self == .a || self == .aaaa }
}

struct BenchmarkConfig: Sendable {
    var rounds: Int
    var timeout: TimeInterval
    var parallelism: Int
    var delayMs: Int
    var recordType: DNSRecordType
    var mode: TestMode
    var shuffle: Bool
    /// Set by the engine for the Website Response Test, the only test that reads the answers' addresses.
    var keepsAddresses = false

    init(rounds: Int, timeout: TimeInterval, parallelism: Int, delayMs: Int, recordType: DNSRecordType, mode: TestMode, shuffle: Bool) {
        self.rounds = max(1, rounds)
        self.timeout = max(0.1, timeout)
        self.parallelism = max(1, parallelism)
        self.delayMs = max(0, delayMs)
        self.recordType = recordType
        self.mode = mode
        self.shuffle = shuffle
    }
}

struct BenchmarkJob: Sendable {
    let round: Int
    let domain: String
}

struct BenchmarkSample: Sendable {
    let serverID: UUID
    let round: Int
    let domain: String
    let result: ProbeResult
    /// Says nothing about the server, so it counts neither way (see `BenchmarkCore.isLeftOut`).
    var isLeftOut = false
    /// The addresses the answer gave, when the test keeps them for the Website Response Test.
    var addresses: [String] = []
}

/// The parts of a benchmark that don't touch UI state, shared by every benchmark engine.
enum BenchmarkCore {
    /// Neutral name used to open sockets / TLS sessions before timing starts.
    static let warmUpName = "example.com"

    static func makeJobs(domains: [String], config: BenchmarkConfig) -> [BenchmarkJob] {
        (1...config.rounds).flatMap { round in
            (config.shuffle ? domains.shuffled() : domains).map { BenchmarkJob(round: round, domain: $0) }
        }
    }

    static func queryName(for domain: String, mode: TestMode) -> String {
        guard mode == .uncached else { return domain }
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        let label = String((0..<12).map { _ in alphabet.randomElement()! })
        return "\(label).\(domain)"
    }

    /// Looks up one website on every server at the same moment, so every server sees the same network conditions.
    /// Answers to real website names carry the addresses the Website Response Test connects to. Uncached mode's made-up
    /// names don't point anywhere real.
    static func keepsAddresses(_ config: BenchmarkConfig) -> Bool {
        config.keepsAddresses && config.mode != .uncached && config.recordType.carriesAddresses
    }

    /// Waits for the job's turn when the test spaces websites out (see `LookupPacer`), then looks it up.
    static func perform(_ job: BenchmarkJob, targets: [ProbeTarget], config: BenchmarkConfig, pacer: LookupPacer?) async -> [BenchmarkSample] {
        await pacer?.waitTurn()
        guard !Task.isCancelled else { return [] }
        return await withTaskGroup(of: BenchmarkSample.self) { group in
            for target in targets {
                group.addTask {
                    let name = queryName(for: job.domain, mode: config.mode)
                    let (result, addresses) = keepsAddresses(config)
                        ? await DNSProber.probeKeepingAddresses(target, name: name, type: config.recordType, timeout: config.timeout)
                        : (await DNSProber.probe(target, name: name, type: config.recordType, timeout: config.timeout), [])
                    let leftOut = await isLeftOut(result, for: job.domain, on: target, config: config)
                    return BenchmarkSample(serverID: target.serverID, round: job.round, domain: job.domain, result: result,
                                           isLeftOut: leftOut, addresses: addresses)
                }
            }
            var collected: [BenchmarkSample] = []
            collected.reserveCapacity(targets.count)
            for await sample in group { collected.append(sample) }
            return collected
        }
    }

    /// Uncached mode's made-up names aren't real websites, and some servers refuse them under a few websites (Cloudflare
    /// under cloudflare.com, OpenDNS under discord.com) while answering the website itself. Nobody would ever meet that
    /// failure, so such a lookup is left out. Timeouts and lost connections always count: they aren't about the name.
    private static func isLeftOut(_ result: ProbeResult, for domain: String, on target: ProbeTarget, config: BenchmarkConfig) async -> Bool {
        guard config.mode == .uncached, result.status == .serverError else { return false }
        let real = await DNSProber.probe(target, name: domain, type: config.recordType, timeout: config.timeout)
        return real.status == .ok
    }

    /// Untimed queries before the real test, as many at once as the test sends, so every connection an encrypted
    /// server will need is already open. In cached mode every website is primed on every server.
    static func warmUp(targets: [ProbeTarget], domains: [String], config: BenchmarkConfig) async {
        let names = config.mode == .cached ? domains : Array(repeating: warmUpName, count: config.parallelism)
        // Priming websites in cached mode is spaced out like the test, so a dropped burst doesn't leave some unprimed.
        // The other warm-up has to go at once: it opens as many connections to each encrypted server as the test uses.
        let pacer = config.mode == .cached ? LookupPacer(delayMs: config.delayMs) : nil
        // A sliding window, so one slow server holds up only its own website, not a whole batch.
        await withTaskGroup(of: Void.self) { group in
            var pending = names.makeIterator()
            func addNext() -> Bool {
                guard let name = pending.next() else { return false }
                group.addTask {
                    await pacer?.waitTurn()
                    await withTaskGroup(of: Void.self) { probes in
                        for target in targets {
                            probes.addTask { _ = await DNSProber.probe(target, name: name, type: config.recordType, timeout: config.timeout) }
                        }
                    }
                }
                return true
            }
            for _ in 0..<config.parallelism where !addNext() { break }
            for await _ in group where !Task.isCancelled { _ = addNext() }
        }
    }
}

/// Starts each website's lookups at least the test's pause apart, counted across every website in flight. Each website
/// goes to every server at once, so several websites starting together send a burst that some routers and ISPs drop
/// part of; on such networks the lost lookups show up as timeouts that a retest then answers.
actor LookupPacer {
    private let interval: UInt64
    private var nextStart: UInt64 = 0

    /// Nil when there's no pause, so nothing waits.
    init?(delayMs: Int) {
        guard delayMs > 0 else { return nil }
        interval = UInt64(delayMs) * 1_000_000
    }

    /// Returns at this caller's turn. The turn is taken before waiting, so callers keep their order and spacing.
    func waitTurn() async {
        let now = DispatchTime.now().uptimeNanoseconds
        let start = max(now, nextStart)
        nextStart = start + interval
        if start > now { try? await Task.sleep(nanoseconds: start - now) }
    }
}
