#if canImport(SwiftUI)
import SwiftUI

struct SettingsView: View {
    let viewModel: SettingsViewModel
    @State private var editorSession: ConnectionEditorSession?
    @State private var showingResetConfirmation = false

    var body: some View {
        Form {
            if let error = viewModel.storageError {
                Section {
                    Text(error).foregroundStyle(.red)
                    if viewModel.isLoadBlocked {
                        Button("Retry Loading") { viewModel.load() }
                    }
                }
            }

            Section("API Connections") {
                ForEach(viewModel.settings.APIs) { connection in
                    ConnectionButton(connection: connection) { id in
                        editorSession = viewModel.editor(for: id)
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            viewModel.deleteConnection(connection.id)
                        }
                    }
                }
                Button("Add Connection") {
                    editorSession = ConnectionEditorSession(connection: APISettings())
                }
            }
            .disabled(viewModel.isLoadBlocked)

            Section {
                Button("Reset Settings", role: .destructive) {
                    showingResetConfirmation = true
                }
            }
        }
        .navigationTitle("Settings")
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog("Reset Settings?", isPresented: $showingResetConfirmation, titleVisibility: .visible) {
            Button("Reset Settings", role: .destructive) { viewModel.resetSettings() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes all saved API connections and API keys. This cannot be undone.")
        }
        .sheet(item: $editorSession) { session in
            NavigationStack {
                APIConfigView(connection: session.connection, viewModel: viewModel) { viewModel.saveConnection($0) }
            }
            .id(session.id)
        }
    }
}
#endif
