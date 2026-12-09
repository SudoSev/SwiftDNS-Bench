import Testing
@testable import SwiftDNSBench

@Suite struct SocketAddressTests {
    @Test func recognisesIPAddresses() {
        for text in ["1.1.1.1", "2606:4700:4700::1111", "[2620:fe::fe]"] {
            #expect(SocketAddress.isIPAddress(text), "\(text)")
        }
        for text in ["dns.google", "1.1.1", "", "300.1.1.1"] {
            #expect(!SocketAddress.isIPAddress(text), "\(text)")
        }
    }
}
