import Testing
@testable import SwiftDNSBench

struct CustomServerTests {
    @Test(arguments: [
        ("1.2.3.4", "1.2.3.4", UInt16(53)),
        (" 1.2.3.4:5353 ", "1.2.3.4", 5353),
        ("2001:db8::1", "2001:db8::1", 53),
        ("[2001:db8::1]", "2001:db8::1", 53),
        ("[2001:db8::1]:5353", "2001:db8::1", 5353),
        ("2001:DB8:0::1", "2001:db8::1", 53),
    ])
    func accepts(input: String, address: String, port: UInt16) throws {
        let parsed = try DNSServer.parseCustom(input).get()
        #expect(parsed.address == address)
        #expect(parsed.port == port)
    }

    @Test(arguments: ["dns.example.com", "https://1.1.1.1/dns-query", "", "1.1.1", "300.1.1.1"])
    func rejectsAddress(input: String) {
        #expect(DNSServer.parseCustom(input).error == .invalidAddress)
    }

    @Test(arguments: ["1.1.1.1:0", "1.1.1.1:70000", "[::1]:x"])
    func rejectsPort(input: String) {
        #expect(DNSServer.parseCustom(input).error == .invalidPort)
    }
}

private extension Result {
    var error: Failure? {
        if case .failure(let error) = self { error } else { nil }
    }
}
