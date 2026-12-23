import Foundation

struct Conversation: Identifiable, Sendable {
    var id: UUID = UUID()
    var title: String = "New chat"
    var messages: [Message] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

struct ChatHistory: Sendable {
    var conversations: [Conversation] = []
    var selectedConversationID: UUID?
}
