import Foundation

struct LanguageModel: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    // The provider's model identifier, not Polylect's persistent identity.
    let name: String

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}
