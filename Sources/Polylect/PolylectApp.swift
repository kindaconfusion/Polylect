import Foundation
import SwiftUI

@main
struct PolylectApp: App {
    // Temporary development settings for an OpenAI-compatible provider.
    private let chatService = ChatService(
        model: "qwen3.5-9b",
        apiKey: ProcessInfo.processInfo.environment["POLYLECT_CHAT_API_KEY"],
        host: "leblanc.tail6c7cc.ts.net"
    )

    var body: some Scene {
        WindowGroup {
            AppView(chatViewModel: ChatViewModel(
                service: chatService,
                historyStore: FileChatHistoryStore()
            ))
        }
    }
}
