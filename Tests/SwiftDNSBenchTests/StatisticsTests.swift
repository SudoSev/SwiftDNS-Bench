import Testing
@testable import SwiftDNSBench

@Suite struct StatisticsTests {
    @Test func fisherIdenticalCountsGivesOne() {
        #expect(abs(Statistics.fisherExactPValue(5, of: 1000, 5, of: 1000) - 1) < 1e-9)
    }

    @Test func fisherDetectsRealDifference() {
        #expect(Statistics.fisherExactPValue(0, of: 1000, 50, of: 1000) < 0.001)
    }
}
