import SwiftUI

struct SettingsView: View {
    let viewModel: SettingsViewModel
    @State private var editingConnection: APISettings?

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
                    Button(connection.name.isEmpty ? connection.URL : connection.name) {
                        editingConnection = connection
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
        }
        .navigationTitle("Settings")
        .toolbar(.visible, for: .navigationBar)
        .sheet(item: $editingConnection) { connection in
            NavigationStack {
                APIConfigView(connection: connection, viewModel: viewModel) { viewModel.saveConnection($0) }
            }
        }
    }
}
