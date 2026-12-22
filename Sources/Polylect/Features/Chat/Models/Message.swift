import Foundation

struct Message: Identifiable, Codable, Sendable {
    var id: UUID = UUID()
    var content: String
    var sender: Int
    var createdAt: Date = Date()
}
