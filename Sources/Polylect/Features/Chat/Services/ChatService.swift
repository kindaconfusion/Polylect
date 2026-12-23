import Foundation
import OpenAI

protocol ChatServicing: Sendable {
    func listModels() async throws -> [String]
    func reply(to messages: [Message], model: String) async throws -> String
}

struct ChatService: ChatServicing {
    private let client: OpenAI

    init(
        apiKey: String?,
        host: String,
        port: Int = 443,
        scheme: String = "https",
        basePath: String = "/v1"
    ) {
        client = OpenAI(configuration: .init(
            token: apiKey,
            host: host,
            port: port,
            scheme: scheme,
            basePath: basePath,
            parsingOptions: .relaxed
        ))
    }

    static func configured(for connection: APISettings) -> ChatService? {
        guard let url = URLComponents(string: connection.URL.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }

        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let key = connection.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return ChatService(
            apiKey: key.isEmpty ? nil : key,
            host: host,
            port: url.port ?? (scheme == "https" ? 443 : 80),
            scheme: scheme,
            basePath: path.isEmpty ? "/v1" : "/" + path
        )
    }

    func listModels() async throws -> [String] {
        try await client.models().data.map(\.id)
    }

    func reply(to messages: [Message], model: String) async throws -> String {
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
