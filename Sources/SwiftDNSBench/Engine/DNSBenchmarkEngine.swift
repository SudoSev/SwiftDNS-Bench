// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation
import Observation

/// Runs one benchmark at a time and publishes what the screen shows: progress four times a second, results once a second.
@Observable @MainActor
final class DNSBenchmarkEngine {
    enum Phase { case idle, warmingUp, running, connecting, finished }

    private(set) var phase = Phase.idle
    private(set) var run: BenchmarkRun?
    private(set) var kind = TestKind.dnsBenchmark
    private(set) var completed = 0
    private(set) var total = 0
    private(set) var round = 0
    private(set) var startedAt: Date?
    /// When the timed lookups began, after warming up (for a website test's connecting step, when it began).
    private(set) var runningSince: Date?
    var notice: String?

    @ObservationIgnored private var working: BenchmarkRun?
    @ObservationIgnored private var resultIndex: [UUID: Int] = [:]
    @ObservationIgnored private var completedCount = 0
    @ObservationIgnored private var latestRound = 0
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    /// Seconds left at the pace so far; nil until a lookup has finished.
    func estimatedRemaining(at now: Date = Date()) -> TimeInterval? {
        guard completed > 0, let runningSince else { return nil }
        return now.timeIntervalSince(runningSince) / Double(completed) * Double(max(0, total - completed))
    }

    func start(kind: TestKind = .dnsBenchmark, servers: [DNSServer], domains: [String], config: BenchmarkConfig, onFinish: @escaping (BenchmarkRun) -> Void) {
        guard phase == .idle || phase == .finished else { return }
        reset()
        self.kind = kind
        var config = config
        if kind == .websiteTest {
            // One lookup of each website's addresses is all the connection test needs.
            config.rounds = 1
            config.mode = .realWorld
            config.recordType = .a
            config.keepsAddresses = true
        }
        phase = .warmingUp
        startedAt = Date()
        runTask = Task { [weak self] in
            await self?.execute(servers: servers, domains: domains, config: config, onFinish: onFinish)
        }
    }

    /// Throws the run away: nothing is saved.
    func stop() {
        runTask?.cancel()
        runTask = nil
        stopTicker()
        reset()
    }

    func dismiss() {
        guard phase == .finished else { return }
        reset()
    }

    func show(_ run: BenchmarkRun) {
        guard phase == .idle || phase == .finished else { return }
        self.run = run
        kind = run.kind
        phase = .finished
    }

    private func reset() {
        phase = .idle
        run = nil
        working = nil
        resultIndex = [:]
        completedCount = 0
        latestRound = 0
        completed = 0
        total = 0
        round = 0
        startedAt = nil
        runningSince = nil
        notice = nil
    }

    private func execute(servers: [DNSServer], domains: [String], config: BenchmarkConfig, onFinish: (BenchmarkRun) -> Void) async {
        DoHClient.shared.reset()
        DoTClient.shared.reset()
        let prepared = await Task.detached(priority: .userInitiated) {
            servers.map { ($0, DNSProber.prepare($0)) }
        }.value
        guard !Task.isCancelled else { return }

        let timeoutMs = Int(config.timeout * 1000)
        var run = BenchmarkRun(rounds: config.rounds, mode: config.mode, recordType: config.recordType, timeoutMs: timeoutMs, domains: domains, kind: kind)
        var targets: [ProbeTarget] = []
        for (server, outcome) in prepared {
            resultIndex[server.id] = resultIndex.count
            switch outcome {
            case .success(let target):
                run.add(ServerResult(server: server, address: server.isSystem ? target.resolvedAddress : server.displayAddress, timeoutMs: timeoutMs))
                targets.append(target)
            case .failure(let error):
                var result = ServerResult(server: server, address: server.isSystem ? "Not detected" : server.displayAddress, timeoutMs: timeoutMs)
                result.lastError = error.localizedDescription
                run.add(result)
            }
        }
        guard !targets.isEmpty else {
            reset()
            notice = "None of the selected servers could be used. Check their addresses."
            return
        }

        let jobs = BenchmarkCore.makeJobs(domains: domains, config: config)
        total = jobs.count * targets.count
        working = run
        publishResults()

        await BenchmarkCore.warmUp(targets: targets, domains: domains, config: config)
        guard !Task.isCancelled else { return }
        await runLookups(jobs, targets: targets, config: config)
        guard !Task.isCancelled else { return }

        if kind == .websiteTest, let addresses = working?.destinationAddresses {
            let check = await connect(to: addresses)
            guard !Task.isCancelled else { return }
            working?.destinationCheck = check
        }

        stopTicker()
        guard var finished = working else { return }
        finished.status = .completed
        finished.duration = Date().timeIntervalSince(startedAt ?? Date())
        working = finished
        publishResults()
        publishProgress()
        phase = .finished
        onFinish(finished)
    }

    /// Runs the jobs, `config.parallelism` at a time, recording what comes back.
    private func runLookups(_ jobs: [BenchmarkJob], targets: [ProbeTarget], config: BenchmarkConfig) async {
        phase = .running
        runningSince = Date()
        startTicker()
        let pacer = LookupPacer(delayMs: config.delayMs)
        await withTaskGroup(of: [BenchmarkSample].self) { group in
            var pending = jobs.makeIterator()
            func addNext() {
                guard let job = pending.next() else { return }
                group.addTask { await BenchmarkCore.perform(job, targets: targets, config: config, pacer: pacer) }
            }
            for _ in 0..<config.parallelism { addNext() }
            for await samples in group {
                // After a stop nothing may touch the state, as a new run could already be using it.
                if Task.isCancelled {
                    group.cancelAll()
                    continue
                }
                record(samples)
                addNext()
            }
        }
    }

    /// Times a connection to every address, 8 at a time, once the lookups are done.
    private func connect(to addresses: [String]) async -> DestinationCheck {
        phase = .connecting
        total = addresses.count
        completedCount = 0
        completed = 0
        runningSince = Date()
        var check = DestinationCheck()
        await withTaskGroup(of: (String, Double?).self) { group in
            var pending = addresses.makeIterator()
            func addNext() {
                guard let address = pending.next() else { return }
                group.addTask { (address, await Self.connectTime(to: address)) }
            }
            for _ in 0..<Self.probesInFlight { addNext() }
            for await (address, time) in group {
                // After a stop nothing may touch the state, as a new run could already be using it.
                if Task.isCancelled {
                    group.cancelAll()
                    continue
                }
                if let time { check.times[address] = time } else { check.unreachable.append(address) }
                working?.destinationCheck = check // so the 1 s publish shows live standings
                completedCount += 1
                addNext()
            }
        }
        check.unreachable.sort()
        return check
    }

    private static let probesInFlight = 8

    /// The probe blocks on a socket, so it runs on a Dispatch thread to keep the cooperative pool free.
    private nonisolated static func connectTime(to address: String) async -> Double? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: DestinationProbe.bestConnectTime(to: address))
            }
        }
    }

    private func record(_ samples: [BenchmarkSample]) {
        for sample in samples where sample.result.status != .cancelled {
            guard let index = resultIndex[sample.serverID] else { continue }
            working?.record(sample, at: index)
            completedCount += 1
        }
        if let latest = samples.first { latestRound = latest.round }
    }

    private func publishResults() {
        run = working
    }

    private func publishProgress() {
        if completed != completedCount { completed = completedCount }
        if round != latestRound { round = latestRound }
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard let self, !Task.isCancelled else { return }
                tick += 1
                publishProgress()
                if tick % 4 == 0 { publishResults() }
            }
        }
    }

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
    }
}
