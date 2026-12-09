import Foundation
import Testing
@testable import SwiftDNSBench

@MainActor
struct WebsiteTestTests {
    private let sites = ["a.example", "b.example", "c.example"]

    /// Three servers that each gave one address per website, with known connection times.
    private func makeRun(kind: TestKind = .websiteTest) -> (run: BenchmarkRun, servers: [ServerResult]) {
        var run = BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 2000, domains: sites, kind: kind)
        let times: [[Double]] = [[10, 10, 10], [10, 30, 10], [50, 30, 10]]
        var check = DestinationCheck()
        for (index, name) in ["Alpha", "Bravo", "Charlie"].enumerated() {
            var result = makeResult(name, ok: 0)
            for (site, domain) in sites.enumerated() {
                let address = "192.0.2.\(index * 10 + site + 1)"
                check.times[address] = times[index][site]
                result.record(BenchmarkSample(
                    serverID: result.id, round: 1, domain: domain,
                    result: ProbeResult(status: .ok, latencyMs: 5, detail: nil), addresses: [address]
                ))
            }
            run.add(result)
        }
        run.destinationCheck = check
        return (run, run.results)
    }

    @Test func reportFindsNearestAndRanksByNearestCount() throws {
        var (run, servers) = makeRun()
        // Answered one website only, with the nearest server: the two it missed count against it.
        var partial = makeResult("Delta", ok: 0)
        partial.record(BenchmarkSample(
            serverID: partial.id, round: 1, domain: "a.example",
            result: ProbeResult(status: .ok, latencyMs: 5, detail: nil), addresses: ["192.0.2.1"]
        ))
        run.add(partial)
        let report = try #require(run.destinationReport)
        #expect(sites.allSatisfy { report.nearestTime($0) == 10 })

        let summaries = servers.map { report.summaries[$0.id] }
        #expect(summaries.map { $0?.nearest } == [3, 2, 1])
        #expect(report.summaries[partial.id]?.nearest == 1)
        #expect(report.summaries[partial.id]?.websites == 3)
        #expect(abs(try #require(summaries[1]).averageExtra - 20.0 / 3) < 0.001)
        #expect(try #require(summaries[2]).averageExtra == 20)
        #expect(report.time(servers[2].id, "a.example") == 50)

        let stranger = makeResult("Aardvark", ok: 1)
        let ranked = report.ranked([servers[2], stranger, partial, servers[0], servers[1]])
        #expect(ranked.map(\.name) == ["Alpha", "Bravo", "Delta", "Charlie", "Aardvark"])
        #expect(report.winner(among: ranked)?.name == "Alpha")
    }

    @Test func runsWithoutKindDecodeAsDNSBenchmark() throws {
        let (run, _) = makeRun(kind: .dnsBenchmark)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(run)) as? [String: Any])
        json["kind"] = nil
        json["destinationCheck"] = nil
        let old = try JSONDecoder().decode(BenchmarkRun.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.kind == .dnsBenchmark)
        #expect(old.destinationCheck == nil)
        #expect(old.destinationReport == nil)

        let (test, _) = makeRun()
        let decoded = try JSONDecoder().decode(BenchmarkRun.self, from: JSONEncoder().encode(test))
        #expect(decoded.kind == .websiteTest)
        #expect(decoded.destinationCheck == test.destinationCheck)
    }

    @Test func addingWebsites() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = LibraryStore(folder: folder)

        let added = try store.addWebsite("https://Example.com/path").get()
        #expect(added.domain == "example.com")
        #expect(added.isEnabled)
        #expect(store.websites.last?.id == added.id)
        #expect(throws: WebsiteError.duplicate) { try store.addWebsite("EXAMPLE.com").get() }
        #expect(throws: WebsiteError.invalid) { try store.addWebsite("not a website").get() }

        store.setWebsitesEnabled([added.id], to: false)
        #expect(store.websites.last?.isEnabled == false)
        store.removeWebsite(store.websites[0].id)
        #expect(store.websites.count == 100)
        store.restoreDefaultWebsites()
        #expect(store.websites.count == 100)
        #expect(!store.websites.contains { $0.id == added.id })
    }

    @Test func websiteTestCSVHasHeaderAndRankedRow() {
        let (run, _) = makeRun()
        let lines = CSVExport.websiteTestCSV(run).split(separator: "\n")
        #expect(lines.first == "Rank,Server,Provider,Address,Protocol,Nearest websites,Websites,Average extra (ms),Median connection (ms),a.example (ms),b.example (ms),c.example (ms)")
        #expect(lines.count == 4)
        #expect(lines[1].hasPrefix("1,Alpha,"))
        #expect(lines[1].hasSuffix(",3,3,0.00,10.00,10.00,10.00,10.00"))
    }
}
