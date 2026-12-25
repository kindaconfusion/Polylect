#if canImport(SwiftUI)
import SwiftUI

struct AppView: View {
    let settingsViewModel: SettingsViewModel
    let chatViewModel: ChatViewModel
    @State private var showingSettings = false

    var body: some View {
        ZStack {
            TabView {
                Tab("Chat", systemImage: "bubble.left") {
                    NavigationStack {
                        ChatView(viewModel: chatViewModel, connections: settingsViewModel.settings.APIs) {
                            showingSettings = true
                        }
                    }
                }

                Tab("Characters", systemImage: "person.fill") {
                    CharacterView()
                }
            }
        }
        .fullScreenCover(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView(viewModel: settingsViewModel)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
        }
    }
}
#endif
