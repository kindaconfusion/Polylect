import SwiftUI

struct SettingsView: View {
    @State private var showingConnectionConfig = false

    var body: some View {
        Form {
            DisclosureGroup("API Connections") {
                Button("OpenRouter") { showingConnectionConfig = true }
            }
        }
        .navigationTitle("Settings")
        .toolbar(.visible, for: .navigationBar)
        .sheet(isPresented: $showingConnectionConfig) {
            NavigationStack {
                APIConfigView()
            }
        }
    }
}
