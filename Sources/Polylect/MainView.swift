import SwiftUI

struct AppView: View {
    let chatViewModel: ChatViewModel
    @State private var showingSettings = false

    var body: some View {
        TabView {
            Tab("Chat", systemImage: "bubble.left") {
                NavigationStack {
                    ChatView(viewModel: chatViewModel) {
                        showingSettings = true
                    }
                    .navigationDestination(isPresented: $showingSettings) {
                        SettingsView()
                    }
                }
            }

            Tab("Characters", systemImage: "person.fill") {
                // bleh
            }
        }
    }
}
