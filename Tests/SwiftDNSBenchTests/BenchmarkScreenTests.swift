import Foundation
import Testing
@testable import SwiftDNSBench

struct CSVExportTests {
    private func makeRun() -> BenchmarkRun {
        var run = BenchmarkRun(rounds: 1, mode: .realWorld, recordType: .a, timeoutMs: 1000, domains: ["example.com"])
        run.add(makeResult("Fast, Inc", latency: 10, ok: 2))
        run.add(makeResult("Silent", ok: 0, timeouts: 1))
        return run
    }

    @Test func resultsHaveHeaderAndOneRowPerServer() {
        let lines = CSVExport.resultsCSV(makeRun()).split(separator: "\n")
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("Rank,Server,Provider,Address,Protocol,Score (ms)"))
        #expect(lines[1].hasPrefix("1,\"Fast, Inc\",,192.0.2.1,UDP,"))
        #expect(lines[1].contains(",10.00,10.00,10.00,10.00,10.00,100.00,0"))
        #expect(lines[2].hasPrefix("2,Silent,,192.0.2.1,UDP,,,"))
    }

    @Test func perWebsiteHasOneColumnPerServer() {
        let lines = CSVExport.perWebsiteCSV(makeRun()).split(separator: "\n")
        #expect(lines[0] == "Website,\"Fast, Inc\",Silent")
        #expect(lines[1] == "example.com,10.00,")
    }
}

@MainActor
struct RunStorageTests {
    private func completedRun() -> BenchmarkRun {
        var run = BenchmarkRun(rounds: 1, mode: .cached, recordType: .a, timeoutMs: 1000, domains: ["example.com"])
        run.add(makeResult("A", ok: 1))
        run.status = .completed
        return run
    }

    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    @Test func newestFirstCappedAndRoundTrips() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let runs = (0..<LibraryStore.runLimit + 2).map { _ in completedRun() }
            runs.forEach(store.addRun)
            #expect(store.runs.count == LibraryStore.runLimit)
            #expect(store.runs.first?.id == runs.last?.id)
            #expect(LibraryStore(folder: folder).runs.map(\.id) == store.runs.map(\.id))
        }
    }

    @Test func deleteAndIgnoreUnfinished() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let run = completedRun()
            store.addRun(run)
            var cancelled = completedRun()
            cancelled.status = .cancelled
            store.addRun(cancelled)
            #expect(store.runs.count == 1)
            store.deleteRun(run.id)
            #expect(store.runs.isEmpty)
        }
    }
}

struct BenchmarkTextTests {
    @Test func copyLabelFollowsProtocol() {
        #expect(WinnerText.copyLabel(for: .udp) == "Copy IP Address")
        #expect(WinnerText.copyLabel(for: .dot) == "Copy Hostname")
        #expect(WinnerText.copyLabel(for: .doh) == "Copy URL")
    }

    @Test func heroLine() {
        let fast = makeResult("Fast", latency: 10, ok: 1)
        let slow = makeResult("Slow", latency: 30, ok: 1)
        var system = slow
        system.isSystem = true
        #expect(WinnerText.heroLine(winner: fast, system: system) == "20.0 ms faster than your current DNS")
        var systemWon = fast
        systemWon.isSystem = true
        #expect(WinnerText.heroLine(winner: systemWon, system: systemWon) == "Your current DNS is the fastest")
        #expect(WinnerText.heroLine(winner: fast, system: nil) == "10.0 ms average")
    }

    @Test func estimate() {
        #expect(LookupEstimate.lookups(servers: 44, websites: 100, rounds: 3) == 13_200)
        #expect(LookupEstimate.text(lookups: 13_200, parallelism: 4) == "about 2 minutes")
        #expect(LookupEstimate.text(lookups: 1_000, parallelism: 4) == "under a minute")
        #expect(LookupEstimate.text(lookups: 8_000, parallelism: 4) == "about 1 minute")
    }

    @Test func answeredShowsDecimalsOnlyBelowNearlyAll() {
        #expect(Format.answered(1) == "100%")
        #expect(Format.answered(0.9997) == "100%")
        #expect(Format.answered(0.987) == "98.7%")
    }
}
