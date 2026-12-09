import Foundation
import Testing
@testable import SwiftDNSBench

@MainActor
struct LibraryStoreTests {
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    @Test func firstLaunchGivesDefaults() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            #expect(store.servers.count == 61)
            #expect(store.websites.count == 100)
        }
    }

    @Test func customServerAndToggleRoundTrip() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            let added = try store.addCustomServer("192.0.2.10").get()
            let toggled = store.servers[1].id
            store.servers[1].isEnabled.toggle()
            let expected = store.servers[1].isEnabled

            let reloaded = LibraryStore(folder: folder)
            #expect(reloaded.servers.contains { $0.id == added.id && $0.isCustom })
            #expect(reloaded.servers.first { $0.id == toggled }?.isEnabled == expected)
        }
    }

    @Test func duplicatesAreRejected() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            #expect(store.addCustomServer("1.1.1.1").error == .duplicate)
            #expect(store.addCustomServer("2606:4700:4700:0::1111").error == .duplicate)
        }
    }

    @Test func customServerLimit() throws {
        try withFolder { folder in
            let store = LibraryStore(folder: folder)
            for i in 0..<LibraryStore.customServerLimit {
                _ = try store.addCustomServer("198.51.\(i / 250).\(i % 250 + 1)").get()
            }
            #expect(store.addCustomServer("203.0.113.1").error == .limitReached)
        }
    }

    @Test func unreadableFileIsKeptAside() throws {
        try withFolder { folder in
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let garbage = Data("not json".utf8)
            try garbage.write(to: folder.appending(path: "servers.json"))

            let store = LibraryStore(folder: folder)
            #expect(store.servers.count == 61)
            #expect(try Data(contentsOf: folder.appending(path: "servers.unreadable.json")) == garbage)
        }
    }
}

private extension Result {
    var error: Failure? {
        if case .failure(let error) = self { error } else { nil }
    }
}
