import Testing
@testable import SwiftDNSBench

@Suite struct LatencyStatsTests {
    @Test func basicStats() {
        let stats = LatencyStats([40, 10, 30, 20])
        #expect(stats.mean == 25)
        #expect(stats.median == 25)
        #expect(stats.minimum == 10)
        #expect(stats.maximum == 40)
    }

    @Test func p95Interpolates() {
        // 11 values: position 0.95 * 10 = 9.5, halfway between 90 and 100.
        #expect(LatencyStats((0...10).map { Double($0 * 10) }).p95 == 95)
    }

    @Test func emptyIsInfinite() {
        let stats = LatencyStats([])
        for value in [stats.mean, stats.median, stats.minimum, stats.maximum, stats.p95] {
            #expect(value == .infinity)
        }
    }
}
