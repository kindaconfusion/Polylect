import Observation

@MainActor
@Observable
final class ChatViewModel {
    var message = ""
    var messages: [Message] = []
    var input: String = ""

    func sendMessage() {
        messages.append(
            Message(content: input, sender: 0)
        )

        input = ""
    }
}
