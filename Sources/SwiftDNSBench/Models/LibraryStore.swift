import Foundation
import Observation
import os

@Observable @MainActor
final class LibraryStore {
    static let customServerLimit = 200
    static let runLimit = 30
    static let defaultFolder = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appending(path: "SwiftDNS Bench", directoryHint: .isDirectory)

    var servers: [DNSServer] {
        didSet { save(servers, as: "servers") }
    }
    var websites: [Website] {
        didSet { save(websites, as: "websites") }
    }

    /// Newest first.
    var runs: [BenchmarkRun] {
        didSet { save(runs, as: "runs") }
    }

    @ObservationIgnored private let folder: URL
    private static let log = Logger(subsystem: "SwiftDNSBench", category: "store")

    init(folder: URL = LibraryStore.defaultFolder, timeZone: TimeZone = .current) {
        self.folder = folder
        let saved: [DNSServer]? = Self.load("servers", in: folder)
        servers = saved ?? DefaultCatalog.servers(timeZone: timeZone)
        websites = Self.load("websites", in: folder) ?? DefaultCatalog.websites
        runs = Self.load("runs", in: folder) ?? []
        // Runs refer to servers by id, so a fresh catalog's ids must outlive this launch.
        if saved == nil { save(servers, as: "servers") }
    }

    @discardableResult
    func addCustomServer(_ input: String) -> Result<DNSServer, CustomServerError> {
        switch DNSServer.parseCustom(input) {
        case .failure(let error):
            return .failure(error)
        case .success(let parsed):
            guard servers.count(where: \.isCustom) < Self.customServerLimit else { return .failure(.limitReached) }
            var server = DNSServer(
                name: parsed.address, provider: "Custom", address: parsed.address,
                port: parsed.port, isCustom: true
            )
            server.name = server.displayAddress
            guard !servers.contains(where: { $0.dedupeKey == server.dedupeKey }) else { return .failure(.duplicate) }
            servers.append(server)
            return .success(server)
        }
    }

    /// Assigns `servers` once, and only when something changes, because every assignment saves.
    func setEnabled(_ ids: Set<UUID>, to isOn: Bool) {
        guard servers.contains(where: { ids.contains($0.id) && $0.isEnabled != isOn }) else { return }
        servers = servers.map { server in
            var server = server
            if ids.contains(server.id) { server.isEnabled = isOn }
            return server
        }
    }

    func removeServer(_ id: UUID) {
        guard servers.contains(where: { $0.id == id && $0.isCustom }) else { return }
        servers.removeAll { $0.id == id }
    }

    @discardableResult
    func addWebsite(_ input: String) -> Result<Website, WebsiteError> {
        guard let domain = Website.normalize(input) else { return .failure(.invalid) }
        guard !websites.contains(where: { $0.domain == domain }) else { return .failure(.duplicate) }
        let website = Website(domain: domain)
        websites = websites + [website]
        return .success(website)
    }

    /// Domains from `Website.parseList`, already normalized and new: added in one save.
    func addWebsites(_ domains: [String]) {
        guard !domains.isEmpty else { return }
        websites = websites + domains.map { Website(domain: $0) }
    }

    func removeWebsite(_ id: UUID) {
        guard websites.contains(where: { $0.id == id }) else { return }
        websites.removeAll { $0.id == id }
    }

    /// Assigns `websites` once, and only when something changes, because every assignment saves.
    func setWebsitesEnabled(_ ids: Set<UUID>, to isOn: Bool) {
        guard websites.contains(where: { ids.contains($0.id) && $0.isEnabled != isOn }) else { return }
        websites = websites.map { website in
            var website = website
            if ids.contains(website.id) { website.isEnabled = isOn }
            return website
        }
    }

    func restoreDefaultWebsites() {
        websites = DefaultCatalog.websites
    }

    func addRun(_ run: BenchmarkRun) {
        guard run.status == .completed else { return }
        runs = Array(([run] + runs).prefix(Self.runLimit))
    }

    func deleteRun(_ id: UUID) {
        guard runs.contains(where: { $0.id == id }) else { return }
        runs.removeAll { $0.id == id }
    }

    private static func load<T: Decodable>(_ name: String, in folder: URL) -> [T]? {
        let file = folder.appending(path: "\(name).json")
        guard let data = try? Data(contentsOf: file) else { return nil }
        if let items = try? JSONDecoder().decode([T].self, from: data) { return items }
        // Keep what the user had instead of overwriting it with defaults.
        let aside = folder.appending(path: "\(name).unreadable.json")
        do {
            try? FileManager.default.removeItem(at: aside)
            try FileManager.default.moveItem(at: file, to: aside)
        } catch {
            log.error("Could not move aside \(name).json: \(error)")
        }
        return nil
    }

    private func save<T: Encodable>(_ items: [T], as name: String) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(items).write(to: folder.appending(path: "\(name).json"), options: .atomic)
        } catch {
            Self.log.error("Could not save \(name).json: \(error)")
        }
    }
}
