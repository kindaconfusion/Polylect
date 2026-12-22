import Foundation
import Observation

@MainActor
@Observable
final class ChatViewModel {
    private let service: any ChatServicing
    var messages: [Message] = []
    var input: String = ""
    private(set) var isSending = false
    private(set) var errorMessage: String?

    init(service: any ChatServicing) {
        self.service = service
    }

    func sendMessage() async {
        let content = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isSending, !content.isEmpty else { return }

        isSending = true
        errorMessage = nil
        messages.append(Message(content: content, sender: 0))
        input = ""
        defer { isSending = false }

        do {
            let reply = try await service.reply(to: messages)
            messages.append(Message(content: reply, sender: 1))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
