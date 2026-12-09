import Foundation

enum WebsiteError: Error, Equatable {
    case invalid, duplicate

    var message: String {
        switch self {
        case .invalid: "Enter a website name like example.com."
        case .duplicate: "That website is already in the list."
        }
    }
}

struct Website: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var domain: String
    var isEnabled = true

    init(id: UUID = UUID(), domain: String, isEnabled: Bool = true) {
        self.id = id
        self.domain = domain
        self.isEnabled = isEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, default: UUID())
        domain = c.value(.domain, default: "")
        isEnabled = c.value(.isEnabled, default: true)
    }

    /// Turns user input such as "https://www.Example.com/path" into "www.example.com"; nil when it isn't a website name.
    static func normalize(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"'<>()[]"))
        if let range = text.range(of: "://") { text = String(text[range.upperBound...]) }
        if let end = text.firstIndex(where: { "/?#".contains($0) }) { text = String(text[..<end]) }
        if let at = text.lastIndex(of: "@") { text = String(text[text.index(after: at)...]) }
        if let colon = text.firstIndex(of: ":") { text = String(text[..<colon]) }
        if text.hasPrefix("*.") { text.removeFirst(2) }
        while text.hasSuffix(".") { text.removeLast() }
        return isValid(text) ? text : nil
    }

    static func isValid(_ domain: String) -> Bool {
        guard domain.utf8.count <= 253, domain.contains(".") else { return false }
        let labels = domain.split(separator: ".", omittingEmptySubsequences: false)
        guard let tld = labels.last, tld.contains(where: \.isLetter) else { return false }
        return labels.allSatisfy { label in
            (1...63).contains(label.utf8.count)
                && !label.hasPrefix("-") && !label.hasSuffix("-")
                && label.utf8.allSatisfy { ($0 >= 97 && $0 <= 122) || ($0 >= 48 && $0 <= 57) || $0 == 45 || $0 == 95 }
        }
    }
}

extension Website {
    /// The websites in pasted text: split on newlines, commas and spaces, normalized, without repeats or ones in `existing`.
    static func parseList(_ text: String, existing: [Website]) -> [String] {
        let separators = CharacterSet(charactersIn: ",").union(.whitespacesAndNewlines)
        var seen = Set(existing.map(\.domain))
        return text.components(separatedBy: separators).compactMap(normalize).filter { seen.insert($0).inserted }
    }
}
