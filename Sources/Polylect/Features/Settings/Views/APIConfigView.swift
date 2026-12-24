import SwiftUI

struct APIConfigView: View {
    @Environment(\.dismiss) private var dismiss
    @State var connection: APISettings
    let viewModel: SettingsViewModel
    let onSave: (APISettings) -> Bool

    @State private var available: [String]?
    @State private var loadError: String?
    @State private var loading = false
    @State private var refreshID: UUID? = UUID()
    @State private var confirmRemoval = false

    private var missing: [String] {
        connection.models?.unavailable.sorted() ?? []
    }

    var body: some View {
        Form {
            Section("Connection Name") {
                TextField("My API", text: $connection.name)
            }

            Section {
                TextField("https://example.com/v1", text: $connection.URL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Base URL")
            } footer: {
                Text("The OpenAI-compatible API endpoint.")
            }

            Section("API Key") {
                SecureField("Enter API key", text: $connection.apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section("Models") {
                Button("Refresh Models") { refreshID = UUID() }
                    .disabled(loading || connection.URL.isEmpty)
                if loading { ProgressView("Fetching models…") }
                if let loadError { Text(loadError).foregroundStyle(.red) }
                if let available, available.isEmpty { Text("No models returned.") }
                ForEach(available ?? connection.enabledModels.sorted(), id: \.self) { name in
                    Toggle(name, isOn: enabled(name))
                }
            }
            if !missing.isEmpty {
                Section("Unavailable Models") {
                    ForEach(missing, id: \.self) { Text($0).foregroundStyle(.secondary) }
                    Button("Remove Unavailable Models", role: .destructive) { confirmRemoval = true }
                }
            }
            if let error = viewModel.storageError {
                Text(error).foregroundStyle(.red)
            }
        }
        .task(id: refreshID) {
            if refreshID != nil, !connection.URL.isEmpty { await refreshModels() }
        }
        .onChange(of: [connection.URL, connection.apiKey]) {
            refreshID = nil
            available = nil
            loadError = nil
            loading = false
            if let models = connection.models {
                connection.models = ModelPreferences(unavailable: models.enabled.union(models.unavailable))
            }
        }
        .alert("Remove unavailable models?", isPresented: $confirmRemoval) {
            Button("Remove", role: .destructive) { connection.models?.unavailable.removeAll() }
            Button("Keep", role: .cancel) {}
        } message: {
            Text("These models will stay disabled until they return.\n" + missing.joined(separator: "\n"))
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
                .disabled(loading)
            }
        }
    }

    private func enabled(_ name: String) -> Binding<Bool> {
        Binding {
            connection.enabledModels.contains(name)
        } set: { enabled in
            var models = connection.models ?? ModelPreferences()
            if enabled {
                models.enabled.insert(name)
            } else {
                models.enabled.remove(name)
            }
            connection.models = models
        }
    }

    private func refreshModels() async {
        guard let service = ChatService.configured(for: connection) else {
            loadError = "Invalid API base URL."
            return
        }
        let request = refreshID
        loading = true
        loadError = nil
        defer { if request == refreshID { loading = false } }
        do {
            let names = try await service.listModels()
            guard !Task.isCancelled, request == refreshID else { return }
            let catalog = Set(names.filter { !$0.isEmpty })
            available = catalog.sorted()
            connection.models?.validate(against: catalog)
            confirmRemoval = !missing.isEmpty
        } catch {
            guard !Task.isCancelled, request == refreshID else { return }
            loadError = "Could not fetch models: \(error.localizedDescription)"
        }
    }
}
