import Foundation
import Testing
@testable import SwiftDNSBench

@Suite struct ComparisonTests {
    private func result(_ name: String, latencies: [Double], isSystem: Bool = false, domain: String = "example.com") -> ServerResult {
        var server = DNSServer(name: name, address: "192.0.2.1")
        server.isSystem = isSystem
        var result = ServerResult(server: server, address: server.address, timeoutMs: 1000)
        for latency in latencies {
            result.record(BenchmarkSample(serverID: server.id, round: 1, domain: domain, result: ProbeResult(status: .ok, latencyMs: latency, detail: nil)))
        }
        return result
    }

    private func run(_ results: [ServerResult], domains: [String] = ["example.com"]) -> BenchmarkRun {
        var run = BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 1000, domains: domains)
        results.forEach { run.add($0) }
        return run
    }

    @Test func wellSeparatedLatenciesAreFaster() throws {
        let fast = result("fast", latencies: (0..<30).map { 10 + Double($0 % 3) })
        let slow = result("slow", latencies: (0..<30).map { 20 + Double($0 % 3) })
        let verdict = try #require(ComparisonVerdict(fast, against: slow))
        #expect(verdict.kind == .faster)
        #expect(verdict.headline == "48% faster")
    }

    @Test func underThreePercentIsTheSame() throws {
        let a = result("a", latencies: Array(repeating: 100, count: 20))
        let b = result("b", latencies: Array(repeating: 98, count: 20))
        #expect(try #require(ComparisonVerdict(b, against: a)).kind == .same)
    }

    @Test func noisyOverlappingSamplesAreTheSame() throws {
        let a = result("a", latencies: [5, 80, 10, 90, 20, 70, 15, 60])
        let b = result("b", latencies: [8, 95, 12, 100, 25, 85, 18, 70])
        let verdict = try #require(ComparisonVerdict(a, against: b))
        #expect(abs(verdict.change) >= ComparisonVerdict.smallChange)
        #expect(verdict.kind == .same)
    }

    @Test func suggestedPutsCurrentDNSFirstAndSkipsSilentServers() {
        var servers = (0..<7).map { result("s\($0)", latencies: [Double($0 + 1)]) }
        servers.append(result("mine", latencies: [50], isSystem: true))
        servers.append(result("silent", latencies: []))
        let run = run(servers)
        let ids = CompareChoice.suggested(for: run)
        let mine = servers[7].id
        #expect(ids.first == mine)
        #expect(ids.count == 5)
        #expect(!ids.contains(servers[8].id))
    }

    @Test func websiteWinsCountOnlyWebsitesTwoServersAnswered() {
        let a = result("a", latencies: [10, 10])
        let b = result("b", latencies: [20, 20])
        var onlyA = result("c", latencies: [])
        onlyA.record(BenchmarkSample(serverID: onlyA.id, round: 1, domain: "solo.test", result: ProbeResult(status: .ok, latencyMs: 5, detail: nil)))
        let wins = run([a, b, onlyA], domains: ["example.com", "solo.test"]).websiteWins(among: [a, b, onlyA])
        #expect(wins.websites == 1)
        #expect(wins.wins[a.id] == 1)
    }
}

@Suite struct HistoryTextTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()
    private let locale = Locale(identifier: "en_US")

    private func date(_ day: Int, hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: 14)) ?? .now
    }

    @Test func datesReadTodayYesterdayThenTheDay() {
        let now = date(9, hour: 22)
        #expect(HistoryText.when(date(9, hour: 9), now: now, calendar: calendar, locale: locale).hasPrefix("Today "))
        #expect(HistoryText.when(date(8, hour: 18), now: now, calendar: calendar, locale: locale).hasPrefix("Yesterday "))
        #expect(HistoryText.when(date(6, hour: 22), now: now, calendar: calendar, locale: locale).hasPrefix("Dec 6, "))
    }

    @Test func setupLineUsesSingularForOne() {
        #expect(HistoryText.setup(servers: 42, websites: 100, rounds: 3) == "42 servers, 100 websites, 3 rounds")
        #expect(HistoryText.setup(servers: 1, websites: 1, rounds: 1) == "1 server, 1 website, 1 round")
    }
}
