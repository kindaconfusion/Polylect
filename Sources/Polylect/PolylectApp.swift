#if canImport(SwiftUI)
import Foundation
import SwiftUI

@main
struct PolylectApp: App {
    @State private var settingsViewModel = SettingsViewModel(settingsStore: FileSettingsStore())

    @State private var chatViewModel = ChatViewModel(
        historyStore: SQLiteChatHistoryStore()
    )

    var body: some Scene {
        WindowGroup {
            AppView(settingsViewModel: settingsViewModel, chatViewModel: chatViewModel)
        }
    }
}
#endif
