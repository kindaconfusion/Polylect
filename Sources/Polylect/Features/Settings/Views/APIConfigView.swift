import SwiftUI

struct APIConfigView: View {
    @Environment(\.dismiss) private var dismiss
    @State var connection: APISettings
    let viewModel: SettingsViewModel
    let onSave: (APISettings) -> Bool

    var body: some View {
        Form {
            if let error = viewModel.storageError {
                Text(error).foregroundStyle(.red)
            }
            TextField("Name", text: $connection.name)
            TextField("API URL", text: $connection.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("API Key", text: $connection.apiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .navigationTitle("Edit Connection")
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if onSave(connection) { dismiss() }
                }
            }
        }
    }
}
