import Testing
@testable import SwiftDNSBench

@Suite struct RankingTests {
    private func run(_ results: [ServerResult]) -> BenchmarkRun {
        var run = BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 1000, domains: ["example.com"])
        results.forEach { run.add($0) }
        return run
    }

    @Test func scoreChargesFailuresAsTimeouts() {
        let result = makeResult("a", latency: 20, ok: 9, timeouts: 1)
        let rate = 0.1
        #expect(abs(result.score - ((1 - rate) * 20 + rate * 1000)) < 1e-9)
    }

    @Test func lowestScoreWinsAndSilentServerRanksLast() {
        let run = run([
            makeResult("slow", latency: 50, ok: 10),
            makeResult("silent", ok: 0, timeouts: 10),
            makeResult("fast", latency: 5, ok: 10),
        ])
        #expect(run.ranked.map(\.name) == ["fast", "slow", "silent"])
        #expect(run.winner?.name == "fast")
    }

    @Test func noWinnerWhenNothingAnswered() {
        #expect(run([makeResult("silent", ok: 0, timeouts: 3)]).winner == nil)
    }

    @Test func equalScoresOrderByName() {
        let run = run([makeResult("b", ok: 5), makeResult("a", ok: 5)])
        #expect(run.ranked.map(\.name) == ["a", "b"])
    }
}
