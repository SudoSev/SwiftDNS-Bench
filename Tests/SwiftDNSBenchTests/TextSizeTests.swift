import Testing
@testable import SwiftDNSBench

@Suite struct TextSizeTests {
    @Test func biggerAndSmallerStepAndClamp() {
        #expect(TextSize.standard.bigger == .large)
        #expect(TextSize.standard.smaller == .medium)
        #expect(TextSize.extraLarge.bigger == .extraLarge)
        #expect(TextSize.small.smaller == .small)
        #expect(TextSize.allCases.contains(.standard))
    }

    @Test func scalesIncreaseAndBodySizeRounds() {
        let scales = TextSize.allCases.map(\.scale)
        #expect(scales == scales.sorted() && Set(scales).count == scales.count)
        #expect((AppFont.body.baseSize * TextSize.small.scale).rounded() == 13)
        #expect(AppFont.body.baseSize * TextSize.standard.scale == 15)
    }

    @Test func rawValueRoundTrips() {
        for size in TextSize.allCases {
            #expect(TextSize(rawValue: size.rawValue) == size)
        }
    }
}
