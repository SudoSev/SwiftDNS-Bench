import Foundation
import Testing
@testable import SwiftDNSBench

struct ServerSpeedTests {
    private let server = DNSServer(name: "Alpha", address: "192.0.2.1")

    private func run(_ kind: TestKind = .dnsBenchmark, name: String = "Alpha", latency: Double = 10, ok: Int, timeouts: Int = 0) -> BenchmarkRun {
        var run = BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 1000, domains: ["example.com"], kind: kind)
        var named = server
        named.name = name
        var result = ServerResult(server: named, address: named.address, timeoutMs: 1000)
        let outcomes = Array(repeating: ProbeResult(status: .ok, latencyMs: latency, detail: nil), count: ok)
            + Array(repeating: ProbeResult.failure(.timeout), count: timeouts)
        for outcome in outcomes {
            result.record(BenchmarkSample(serverID: server.id, round: 1, domain: "example.com", result: outcome))
        }
        run.add(result)
        return run
    }

    @Test func averagesAcrossRunsAndTakesLatestFromTheNewest() throws {
        let speed = try #require(ServerSpeed.all(in: [run(name: "New", latency: 30, ok: 2), run(latency: 10, ok: 2)])[server.id])
        #expect(speed.average == 20)
        #expect(speed.answered == 1)
        #expect(speed.tests == 2)
        #expect(speed.latest.name == "New")
    }

    @Test func aRunWithNoAnswersCountsAtItsTimeout() throws {
        let speed = try #require(ServerSpeed.all(in: [run(ok: 0, timeouts: 2), run(latency: 10, ok: 2)])[server.id])
        #expect(speed.average == 505)
        #expect(speed.answered == 0.5)
    }

    @Test func websiteTestRunsAreIgnored() {
        #expect(ServerSpeed.all(in: [run(.websiteTest, ok: 2)]).isEmpty)
    }
}

struct BestLineTests {
    private func speed(_ average: Double, isSystem: Bool = false) -> ServerSpeed {
        let server = DNSServer(name: "S", address: "192.0.2.1", isSystem: isSystem)
        return ServerSpeed(latest: ServerResult(server: server, address: server.address, timeoutMs: 1000), average: average, answered: 1, tests: 1)
    }

    @Test func comparesWithTheSystemServer() {
        #expect(WinnerText.bestLine(best: speed(20), system: speed(35)) == "15.0 ms faster than your current DNS")
        #expect(WinnerText.bestLine(best: speed(20, isSystem: true), system: speed(20, isSystem: true)) == "Your current DNS is the fastest")
        #expect(WinnerText.bestLine(best: speed(20), system: nil) == nil)
    }
}
