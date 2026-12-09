import Foundation
import Testing
@testable import SwiftDNSBench

/// Opt in with SWIFTDNS_NETWORK_TESTS=1; these talk to real servers.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SWIFTDNS_NETWORK_TESTS"] == "1"))
struct NetworkTests {
    private func target(_ server: DNSServer) throws -> ProbeTarget {
        try DNSProber.prepare(server).get()
    }

    @Test func udp() async throws {
        let target = try target(DNSServer(name: "Cloudflare", address: "1.1.1.1"))
        let result = await DNSProber.probe(target, name: "example.com", type: .a, timeout: 3)
        #expect(result.status == .ok)
        #expect(result.latencyMs > 0)
    }

    @Test func dot() async throws {
        let target = try target(DNSServer(name: "Cloudflare", address: "one.one.one.one", port: 853, proto: .dot))
        let result = await DNSProber.probe(target, name: "example.com", type: .a, timeout: 5)
        #expect(result.status == .ok)
    }

    @Test func doh() async throws {
        let target = try target(DNSServer(name: "Cloudflare", address: "https://cloudflare-dns.com/dns-query", port: 443, proto: .doh))
        let result = await DNSProber.probe(target, name: "example.com", type: .a, timeout: 5)
        #expect(result.status == .ok)
    }

    @Test func probeKeepingAddresses() async throws {
        let target = try target(DNSServer(name: "Cloudflare", address: "1.1.1.1"))
        let (result, addresses) = await DNSProber.probeKeepingAddresses(target, name: "example.com", type: .a, timeout: 3)
        #expect(result.status == .ok)
        #expect(!addresses.isEmpty)
    }

    @Test func unreachableServerTimesOutOnTime() async throws {
        let target = try target(DNSServer(name: "Nowhere", address: "192.0.2.1"))
        let started = Date()
        let result = await DNSProber.probe(target, name: "example.com", type: .a, timeout: 0.5)
        #expect(result.status == .timeout)
        #expect(Date().timeIntervalSince(started) < 2)
    }
}
