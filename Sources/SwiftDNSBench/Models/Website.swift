import Foundation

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
}
