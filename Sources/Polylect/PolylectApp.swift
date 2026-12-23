import Foundation
import SwiftUI

@main
struct PolylectApp: App {
    // Temporary development settings for an OpenAI-compatible provider.
    private static let chatService = ChatService(
        model: "qwen3.5-9b",
        apiKey: ProcessInfo.processInfo.environment["POLYLECT_CHAT_API_KEY"],
        host: "leblanc.tail6c7cc.ts.net"
    )

    @State private var settingsViewModel = SettingsViewModel(settingsStore: FileSettingsStore())

    @State private var chatViewModel = ChatViewModel(
        service: Self.chatService,
        historyStore: SQLiteChatHistoryStore()
    )

    var body: some Scene {
        WindowGroup {
            AppView(settingsViewModel: settingsViewModel, chatViewModel: chatViewModel)
        }
    }
}
