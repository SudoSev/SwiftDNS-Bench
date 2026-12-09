// Adapted from DNS Pulse (https://github.com/zivkogodzirov/DNSPulse)
// MIT License, Copyright (c) 2026 zivkogodzirov. See THIRD_PARTY_NOTICES.md.

import Foundation

// DNS also decides which of a website's servers you connect to: big websites run copies in many places, and the
// answer picks one. A DNS that answers quickly can still send you to a far server. The Website Response Test connects
// to the server each DNS pointed to for each website and compares how near they are.

/// Connection times to the servers a test's answers pointed to (see `DestinationProbe`).
struct DestinationCheck: Codable, Hashable, Sendable {
    var date = Date()
    /// Best connection time in milliseconds, per address.
    var times: [String: Double] = [:]
    /// Addresses that never connected.
    var unreachable: [String] = []
}

/// What the Website Response Test found, per server and website.
struct DestinationReport {
    struct Summary {
        /// Websites with a measured connection.
        let websites: Int
        /// Websites where this server's choice was clearly farther than the nearest any server found.
        let farther: Int
        /// Average milliseconds more than the nearest server, over `websites`.
        let averageExtra: Double
        /// Median connection time to the servers it chose.
        let medianTime: Double

        var nearest: Int { websites - farther }
    }

    /// A choice counts as farther only when it is both this many milliseconds and this much slower than the
    /// nearest, so the small jitter between two equally near servers doesn't count.
    static let fartherByMs = 5.0
    static let fartherByRatio = 1.3

    /// Connection time per server and website: the average over the addresses that server gave for it.
    private let times: [UUID: [String: Double]]
    /// Websites where none of a server's addresses connected.
    private let unreachable: [UUID: Set<String>]
    /// The nearest server any DNS found, per website.
    private let nearest: [String: Double]
    let summaries: [UUID: Summary]

    init(run: BenchmarkRun) {
        var times: [UUID: [String: Double]] = [:]
        var unreachable: [UUID: Set<String>] = [:]
        var nearest: [String: Double] = [:]
        if let check = run.destinationCheck {
            for result in run.results {
                let perSite = Self.siteTimes(of: result, in: check)
                if !perSite.isEmpty { times[result.id] = perSite }
                for (domain, time) in perSite { nearest[domain] = min(nearest[domain] ?? .infinity, time) }
                for (domain, given) in result.destinations ?? [:] where perSite[domain] == nil && given.contains(where: check.unreachable.contains) {
                    unreachable[result.id, default: []].insert(domain)
                }
            }
        }

        var summaries: [UUID: Summary] = [:]
        for (id, perSite) in times {
            var extras: [Double] = []
            var farther = 0
            for (domain, time) in perSite {
                guard let best = nearest[domain] else { continue }
                extras.append(time - best)
                if Self.isFarther(time, than: best) { farther += 1 }
            }
            summaries[id] = Summary(
                websites: perSite.count, farther: farther,
                averageExtra: extras.isEmpty ? 0 : extras.reduce(0, +) / Double(extras.count),
                medianTime: LatencyStats.percentile(perSite.values.sorted(), 0.5)
            )
        }

        self.times = times
        self.unreachable = unreachable
        self.nearest = nearest
        self.summaries = summaries
    }

    /// Per website, the time to connect to the server `result` sent you to: the average over the addresses it gave
    /// that connected.
    private static func siteTimes(of result: ServerResult, in check: DestinationCheck) -> [String: Double] {
        var times: [String: Double] = [:]
        for (domain, given) in result.destinations ?? [:] {
            let measured = given.compactMap { check.times[$0] }
            if !measured.isEmpty { times[domain] = measured.reduce(0, +) / Double(measured.count) }
        }
        return times
    }

    static func isFarther(_ time: Double, than nearest: Double) -> Bool {
        time - nearest >= fartherByMs && time >= nearest * fartherByRatio
    }

    /// Milliseconds to connect to the server `server` chose for `domain`; `.infinity` when it never connected, nil when
    /// there's nothing to show.
    func time(_ server: UUID, _ domain: String) -> Double? {
        if let time = times[server]?[domain] { return time }
        return unreachable[server]?.contains(domain) == true ? .infinity : nil
    }

    func nearestTime(_ domain: String) -> Double? { nearest[domain] }

    /// Servers whose picks are nearest first: smallest share of websites sent farther, then the smallest average
    /// extra, then name. Servers with nothing measured come last.
    func ranked(_ results: [ServerResult]) -> [ServerResult] {
        results.sorted { a, b in
            switch (summaries[a.id], summaries[b.id]) {
            case let (x?, y?):
                let shareA = Double(x.farther) / Double(x.websites), shareB = Double(y.farther) / Double(y.websites)
                if shareA != shareB { return shareA < shareB }
                if x.averageExtra != y.averageExtra { return x.averageExtra < y.averageExtra }
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): break
            }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    func winner(among results: [ServerResult]) -> ServerResult? {
        ranked(results).first { summaries[$0.id] != nil }
    }
}

extension BenchmarkRun {
    /// Every different address the test's answers gave.
    var destinationAddresses: [String] {
        Array(Set(results.flatMap { ($0.destinations ?? [:]).values.flatMap { $0 } })).sorted()
    }
}

// MARK: - Measuring

/// Times TCP handshakes. A handshake takes one round trip and asks nothing of the website, so it measures how far
/// away the server is and not how busy it is.
enum DestinationProbe {
    /// Milliseconds to connect to `address` on `port`, or nil if it doesn't connect within `timeout`. Blocks, so call it
    /// off the main thread.
    static func connectTime(to address: String, port: UInt16 = 443, timeout: TimeInterval) -> Double? {
        guard let resolved = SocketAddress.resolve(host: address, port: port) else { return nil }
        let fd = socket(resolved.family, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))

        let start = DispatchTime.now().uptimeNanoseconds
        let connected = resolved.address.withUnsafeBytes { raw in
            raw.baseAddress.map { connect(fd, $0.assumingMemoryBound(to: sockaddr.self), socklen_t(raw.count)) } ?? -1
        }
        if connected != 0 {
            guard errno == EINPROGRESS else { return nil }
            var descriptor = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
            guard poll(&descriptor, 1, Int32(timeout * 1000)) == 1 else { return nil }
            var error: Int32 = 0
            var length = socklen_t(MemoryLayout<Int32>.size)
            guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &length) == 0, error == 0 else { return nil }
        }
        return Double(DispatchTime.now().uptimeNanoseconds &- start) / 1_000_000
    }

    /// The best of `tries` handshakes, so a passing delay on one doesn't count.
    static func bestConnectTime(to address: String, tries: Int = 3, timeout: TimeInterval = 2) -> Double? {
        var best: Double?
        for _ in 0..<tries {
            guard let time = connectTime(to: address, timeout: timeout) else {
                // One that never connects won't on the next try either; don't wait twice more.
                if best == nil { return nil }
                continue
            }
            best = min(best ?? .infinity, time)
        }
        return best
    }
}
