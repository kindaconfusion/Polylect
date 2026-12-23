import SwiftUI

struct AppView: View {
    let chatViewModel: ChatViewModel
    @State private var showingSettings = false

    var body: some View {
        ZStack {
            TabView {
                Tab("Chat", systemImage: "bubble.left") {
                    NavigationStack {
                        ChatView(viewModel: chatViewModel) {
                            showingSettings = true
                        }
                    }
                }

                Tab("Characters", systemImage: "person.fill") {
                    // bleh
                }
            }
        }
        .fullScreenCover(isPresented: $showingSettings) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
        }
    }
}
