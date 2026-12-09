import Foundation

enum RegionFilter: Hashable, CaseIterable {
    case all
    case region(Region)

    static var allCases: [RegionFilter] { [.all] + Region.allCases.map(RegionFilter.region) }

    var title: String {
        switch self {
        case .all: "All regions"
        case .region(let region): region.title
        }
    }
}

enum StatusFilter: CaseIterable {
    case all, on, off

    var title: String {
        switch self {
        case .all: "All"
        case .on: "On"
        case .off: "Off"
        }
    }
}

enum ServerList {
    /// Keeps catalog order. The System and Custom rows only show under All regions; `proto` nil shows every protocol.
    static func visible(
        _ servers: [DNSServer], filter: RegionFilter, status: StatusFilter = .all, proto: DNSProtocol? = nil, query: String
    ) -> [DNSServer] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return servers.filter { server in
            switch status {
            case .all: break
            case .on: guard server.isEnabled else { return false }
            case .off: guard !server.isEnabled else { return false }
            }
            if let proto, server.proto != proto { return false }
            switch filter {
            case .all: break
            case .region(let region):
                guard server.region == region, !server.isSystem, !server.isCustom else { return false }
            }
            return query.isEmpty || [server.name, server.provider, server.displayAddress].contains {
                $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    /// Every id from `anchor` to `clicked`, inclusive, in either direction.
    static func rangeIDs(visible: [UUID], anchor: UUID?, clicked: UUID) -> [UUID] {
        guard let anchor, let from = visible.firstIndex(of: anchor), let to = visible.firstIndex(of: clicked) else {
            return [clicked]
        }
        return Array(visible[min(from, to)...max(from, to)])
    }

    /// The first character plus the first digit after it: "Quad9" gives "Q9", "Google" gives "G".
    static func avatarInitials(_ name: String) -> String {
        guard let first = name.first else { return "" }
        let digit = name.dropFirst().first(where: \.isNumber)
        return String(first).uppercased() + (digit.map(String.init) ?? "")
    }
}
