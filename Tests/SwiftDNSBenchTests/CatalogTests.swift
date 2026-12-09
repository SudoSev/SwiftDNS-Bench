import Foundation
import Testing
@testable import SwiftDNSBench

struct CatalogTests {
    @Test func catalogShape() {
        let servers = DefaultCatalog.servers()
        #expect(servers.count == 61)
        let system = servers.filter(\.isSystem)
        #expect(system.count == 1)
        #expect(system.first?.isEnabled == false)
        #expect(Set(servers.map(\.dedupeKey)).count == servers.count)
        #expect(servers.count(where: { $0.region == .europe }) == 8)
        #expect(servers.count(where: { $0.region == .asia }) == 7)
        #expect(servers.count(where: { $0.region == .northAmerica }) == 1)
    }

    @Test func websitesAreUnique() {
        let sites = DefaultCatalog.websites
        #expect(sites.count == 100)
        #expect(Set(sites.map(\.domain)).count == 100)
    }
}

struct DefaultOnTests {
    private let ipv6Names: Set = ["Cloudflare IPv6", "Google IPv6", "Quad9 IPv6"]

    private func servers(in zone: String) throws -> [DNSServer] {
        DefaultCatalog.servers(timeZone: try #require(TimeZone(identifier: zone)))
    }

    private func enabledRegions(_ zone: String) throws -> Set<Region> {
        Set(try servers(in: zone).filter { $0.isEnabled && $0.region != .global }.map { $0.region })
    }

    @Test func onlyLocalRegionIsEnabled() throws {
        #expect(try enabledRegions("Europe/Berlin") == [.europe])
        #expect(try enabledRegions("Asia/Tokyo") == [.asia])
        #expect(try enabledRegions("America/Chicago") == [.northAmerica])
    }

    @Test func globalAndIPv6Rules() throws {
        for server in try servers(in: "Europe/Berlin") {
            if ipv6Names.contains(server.name) {
                #expect(!server.isEnabled)
            } else if server.region == .global && !server.isSystem {
                #expect(server.isEnabled, "\(server.name)")
            }
        }
    }
}
