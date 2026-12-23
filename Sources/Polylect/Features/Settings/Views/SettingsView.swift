import SwiftUI

struct SettingsView: View {
    let viewModel: SettingsViewModel
    @State private var editingConnection: APISettings?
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
                    Button {
                        editingConnection = connection
                    } label: {
                        Text(connection.name.isEmpty ? connection.URL : connection.name)
                            .foregroundStyle(.white)
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            viewModel.deleteConnection(connection.id)
                        }
                    }
                }
                Button("Add Connection") { editingConnection = APISettings() }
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
        .sheet(item: $editingConnection) { connection in
            NavigationStack {
                APIConfigView(connection: connection, viewModel: viewModel) { viewModel.saveConnection($0) }
            }
        }
    }
}
