import Foundation
@testable import SwiftDNSBench

/// A result for one server with `ok` answered lookups of `latency` ms and `timeouts` timeouts.
func makeResult(_ name: String, latency: Double = 10, ok: Int, timeouts: Int = 0, timeoutMs: Int = 1000) -> ServerResult {
    let server = DNSServer(name: name, address: "192.0.2.1")
    var result = ServerResult(server: server, address: server.address, timeoutMs: timeoutMs)
    let outcomes = Array(repeating: ProbeResult(status: .ok, latencyMs: latency, detail: nil), count: ok)
        + Array(repeating: ProbeResult.failure(.timeout), count: timeouts)
    for outcome in outcomes {
        result.record(BenchmarkSample(serverID: server.id, round: 1, domain: "example.com", result: outcome))
    }
    return result
}
