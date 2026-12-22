import Foundation

struct Message: Identifiable, Codable {
    var id: UUID = UUID()
    var content: String
    var sender: Int
    var createdAt: Date = Date()
}