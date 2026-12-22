import Foundation
import OpenAI

protocol ChatServicing: Sendable {
    func reply(to messages: [Message]) async throws -> String
}

struct ChatService: ChatServicing {
    private let client: OpenAI
    private let model: String

    init(
        model: String,
        apiKey: String?,
        host: String,
        port: Int = 443,
        scheme: String = "https",
        basePath: String = "/v1"
    ) {
        self.model = model
        client = OpenAI(configuration: .init(
            token: apiKey,
            host: host,
            port: port,
            scheme: scheme,
            basePath: basePath
        ))
    }

    func reply(to messages: [Message]) async throws -> String {
        let history: [ChatQuery.ChatCompletionMessageParam] = messages.map { message in
            if message.sender == 0 {
                return .user(.init(content: .string(message.content)))
            }
            return .assistant(.init(content: .textContent(message.content)))
        }

        let result = try await client.chats(query: ChatQuery(messages: history, model: model))
        guard let reply = result.choices.first?.message.content,
              !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ReplyError.emptyReply
        }
        return reply
    }

    private enum ReplyError: LocalizedError {
        case emptyReply

        var errorDescription: String? { "The provider returned no reply text." }
    }
}
