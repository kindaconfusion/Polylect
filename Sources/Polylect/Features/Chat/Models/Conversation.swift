import Foundation

struct Conversation: Identifiable, Codable, Sendable {
    var id: UUID = UUID()
    var title: String = "New chat"
    var messages: [Message] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

struct ChatHistory: Codable, Sendable {
    var conversations: [Conversation] = []
    var selectedConversationID: UUID?
}
