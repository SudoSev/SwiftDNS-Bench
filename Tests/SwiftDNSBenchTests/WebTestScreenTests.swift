import Foundation
import Testing
@testable import SwiftDNSBench

struct WebTestScreenTests {
    @Test func pasteParsingSplitsDedupesAndSkipsListed() {
        let existing = [Website(domain: "listed.example")]
        let text = "One.example, two.example\nhttps://Three.example/path  one.example\nnot a site\nlisted.example"
        #expect(Website.parseList(text, existing: existing) == ["one.example", "two.example", "three.example"])
        #expect(Website.parseList("", existing: existing).isEmpty)
    }

    @Test func heroLine() {
        let summary = DestinationReport.Summary(websites: 100, nearest: 81, averageExtra: 1.2, medianTime: 20)
        #expect(WinnerText.webLine(summary) == "Nearest on 81 of 100 websites, 1.2 ms from the best on average")
        #expect(WinnerText.webLine(summary, soFar: true) == "Nearest on 81 of 100 websites so far \u{00B7} 1.2 ms from the best on average")
        #expect(WinnerText.webLine(nil) == "Check your network connection")
    }

    @Test func estimateAddsConnectionTime() {
        #expect(LookupEstimate.webText(lookups: 1_000, parallelism: 4, websites: 100) == "under a minute")
        #expect(LookupEstimate.webText(lookups: 1_000, parallelism: 4, websites: 400) == "about 1 minute")
        #expect(LookupEstimate.webText(lookups: 13_200, parallelism: 4, websites: 100) == "about 2 minutes")
    }

    @Test func historyFiltersByKindAndHidesRoundsForWebTests() {
        func run(_ kind: TestKind) -> BenchmarkRun {
            BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 1000, domains: [], kind: kind)
        }
        let runs = [run(.dnsBenchmark), run(.websiteTest), run(.websiteTest)]
        #expect(HistoryFilter.all.apply(to: runs).count == 3)
        #expect(HistoryFilter.benchmark.apply(to: runs).map(\.kind) == [.dnsBenchmark])
        #expect(HistoryFilter.websiteTest.apply(to: runs).count == 2)
        #expect(HistoryText.setup(servers: 42, websites: 100, rounds: nil) == "42 servers, 100 websites")
    }
}
