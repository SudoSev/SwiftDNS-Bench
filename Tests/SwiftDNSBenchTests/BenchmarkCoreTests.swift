import Testing
@testable import SwiftDNSBench

@Suite struct BenchmarkCoreTests {
    private func config(mode: TestMode = .realWorld, rounds: Int = 3) -> BenchmarkConfig {
        BenchmarkConfig(rounds: rounds, timeout: 1, parallelism: 2, delayMs: 0, recordType: .a, mode: mode, shuffle: false)
    }

    @Test func makeJobsCoversEveryRoundAndDomain() {
        let jobs = BenchmarkCore.makeJobs(domains: ["a.com", "b.com"], config: config())
        #expect(jobs.count == 6)
        #expect(jobs.map(\.round) == [1, 1, 2, 2, 3, 3])
    }

    @Test func queryNameByMode() {
        #expect(BenchmarkCore.queryName(for: "example.com", mode: .realWorld) == "example.com")
        #expect(BenchmarkCore.queryName(for: "example.com", mode: .cached) == "example.com")
        let name = BenchmarkCore.queryName(for: "example.com", mode: .uncached)
        #expect(name.hasSuffix(".example.com"))
        let label = name.dropLast(".example.com".count)
        #expect(label.count == 12)
        #expect(label.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber) })
    }
}
