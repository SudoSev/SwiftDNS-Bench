import Testing
@testable import SwiftDNSBench

@Suite struct FailureChargeTests {
    @Test func usualServersShareOneRateOutlierKeepsOwn() {
        let results = [
            makeResult("a", ok: 1000),
            makeResult("b", ok: 999, timeouts: 1),
            makeResult("c", ok: 998, timeouts: 2),
            makeResult("d", ok: 700, timeouts: 300),
        ]
        let charged = FailureCharge.apply(to: results)
        let pooled = 3.0 / 3000
        for index in 0..<3 {
            let rate = charged[index].chargedFailureRate
            #expect(rate != nil && abs(rate! - pooled) < 1e-12)
        }
        #expect(charged[3].chargedFailureRate == nil)
    }
}
