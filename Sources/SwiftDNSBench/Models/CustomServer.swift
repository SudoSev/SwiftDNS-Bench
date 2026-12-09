import Foundation

enum CustomServerError: Error, Equatable {
    case invalidAddress, invalidPort, duplicate, limitReached

    var message: String {
        switch self {
        case .invalidAddress: "Enter an IPv4 or IPv6 address, like 1.1.1.1"
        case .invalidPort: "Port must be 1 to 65535"
        case .duplicate: "That server is already in the list"
        case .limitReached: "You can add up to 200 servers"
        }
    }
}

extension DNSServer {
    /// Parses `1.2.3.4`, `1.2.3.4:5353`, `2001:db8::1`, `[2001:db8::1]` or `[2001:db8::1]:5353`.
    /// Returns the address in canonical form.
    static func parseCustom(_ input: String) -> Result<(address: String, port: UInt16), CustomServerError> {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var host = text
        var portText: Substring?

        if text.hasPrefix("[") {
            guard let close = text.firstIndex(of: "]") else { return .failure(.invalidAddress) }
            host = String(text[text.index(after: text.startIndex)..<close])
            let rest = text[text.index(after: close)...]
            if !rest.isEmpty {
                guard rest.hasPrefix(":") else { return .failure(.invalidAddress) }
                portText = rest.dropFirst()
            }
        } else if text.filter({ $0 == ":" }).count == 1, let colon = text.firstIndex(of: ":") {
            host = String(text[..<colon])
            portText = text[text.index(after: colon)...]
        }

        guard let address = canonicalIP(host) else { return .failure(.invalidAddress) }
        guard let portText else { return .success((address, 53)) }
        guard let port = UInt16(portText), port != 0 else { return .failure(.invalidPort) }
        return .success((address, port))
    }

    private static func canonicalIP(_ text: String) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
        var v4 = in_addr()
        if inet_pton(AF_INET, text, &v4) == 1 {
            return inet_ntop(AF_INET, &v4, &buffer, socklen_t(buffer.count)).map { String(cString: $0) }
        }
        var v6 = in6_addr()
        if inet_pton(AF_INET6, text, &v6) == 1 {
            return inet_ntop(AF_INET6, &v6, &buffer, socklen_t(buffer.count)).map { String(cString: $0) }
        }
        return nil
    }
}
