import Foundation
import Testing
@testable import SwiftDNSBench

struct ServerListTests {
    private let ids = (0..<4).map { _ in UUID() }

    @Test func rangeRunsForward() {
        #expect(ServerList.rangeIDs(visible: ids, anchor: ids[1], clicked: ids[3]) == Array(ids[1...3]))
    }

    @Test func rangeRunsBackward() {
        #expect(ServerList.rangeIDs(visible: ids, anchor: ids[3], clicked: ids[1]) == Array(ids[1...3]))
    }

    @Test func rangeOfAnchorOnItselfIsOneRow() {
        #expect(ServerList.rangeIDs(visible: ids, anchor: ids[2], clicked: ids[2]) == [ids[2]])
    }

    @Test func rangeWithoutAnchorIsTheClickedRow() {
        #expect(ServerList.rangeIDs(visible: ids, anchor: nil, clicked: ids[2]) == [ids[2]])
    }

    @Test func rangeWithHiddenAnchorIsTheClickedRow() {
        #expect(ServerList.rangeIDs(visible: ids, anchor: UUID(), clicked: ids[2]) == [ids[2]])
    }

    private let servers = [
        DNSServer(name: "Current System DNS", address: "198.51.100.1", isSystem: true),
        DNSServer(name: "Custom Café", provider: "Custom", address: "192.0.2.7", isCustom: true),
        DNSServer(name: "Cloudflare", provider: "Cloudflare", address: "1.1.1.1"),
        DNSServer(name: "Quad9", provider: "Quad9", address: "9.9.9.9", region: .europe),
    ]

    @Test func regionFilterHidesSystemAndCustomRows() {
        #expect(ServerList.visible(servers, filter: .region(.global), query: "").map(\.name) == ["Cloudflare"])
    }

    @Test func allKeepsEverythingInOrder() {
        #expect(ServerList.visible(servers, filter: .all, query: "").map(\.name) == servers.map(\.name))
    }

    @Test func statusAndProtocolFiltersNarrowTheList() {
        var list = servers
        list[2].isEnabled = false
        list[3].proto = .doh
        #expect(ServerList.visible(list, filter: .all, status: .off, query: "").map(\.name) == ["Cloudflare"])
        #expect(ServerList.visible(list, filter: .all, status: .on, query: "").map(\.name) == ["Current System DNS", "Custom Café", "Quad9"])
        #expect(ServerList.visible(list, filter: .all, proto: .doh, query: "").map(\.name) == ["Quad9"])
        #expect(ServerList.visible(list, filter: .all, status: .off, proto: .doh, query: "").isEmpty)
    }

    @Test func queryMatchesNameProviderAndAddress() {
        #expect(ServerList.visible(servers, filter: .all, query: "cloudFLARE").map(\.name) == ["Cloudflare"])
        #expect(ServerList.visible(servers, filter: .all, query: " custom ").map(\.name) == ["Custom Café"])
        #expect(ServerList.visible(servers, filter: .all, query: "9.9.9").map(\.name) == ["Quad9"])
        #expect(ServerList.visible(servers, filter: .all, query: "cafe").map(\.name) == ["Custom Café"])
    }

    @Test func avatarInitials() {
        #expect(ServerList.avatarInitials("Quad9") == "Q9")
        #expect(ServerList.avatarInitials("Level3") == "L3")
        #expect(ServerList.avatarInitials("DNS4EU") == "D4")
        #expect(ServerList.avatarInitials("Google") == "G")
    }
}

@MainActor
struct LibraryStoreEditingTests {
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    @Test func setEnabledChangesOnlyTheGivenIDs() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let target = store.servers[0]
            let others = store.servers.dropFirst().map(\.isEnabled)
            store.setEnabled([target.id], to: !target.isEnabled)
            #expect(store.servers[0].isEnabled == !target.isEnabled)
            #expect(store.servers.dropFirst().map(\.isEnabled) == others)
        }
    }

    @Test func setEnabledWithNoChangeWritesNothing() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let file = folder.appending(path: "servers.json")
            #expect(FileManager.default.fileExists(atPath: file.path)) // the first launch saves the catalog
            try FileManager.default.removeItem(at: file)
            let server = store.servers[0]
            store.setEnabled([server.id], to: server.isEnabled)
            #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "servers.json").path))
        }
    }

    @Test func removeServerOnlyRemovesCustomServers() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let custom = try store.addCustomServer("192.0.2.10").get()
            store.removeServer(custom.id)
            #expect(!store.servers.contains { $0.id == custom.id })
            let count = store.servers.count
            store.removeServer(store.servers[0].id)
            #expect(store.servers.count == count)
        }
    }
}
