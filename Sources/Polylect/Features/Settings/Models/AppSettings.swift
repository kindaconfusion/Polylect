import Foundation

struct AppSettings: Codable {
    var APIs: [APISettings] = []
}

struct APISettings: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var URL = ""
    var apiKey = ""
    // Older settings files have no saved model choices.
    var models: ModelPreferences?

    var enabledModels: Set<LanguageModel> {
        models?.enabled ?? []
    }
}

// Each presentation owns a fresh draft, even when reopening the same connection.
struct ConnectionEditorSession: Identifiable {
    let id = UUID()
    let connection: APISettings
}

struct ModelPreferences: Codable, Equatable {
    var enabled: Set<LanguageModel> = []
    var unavailable: Set<LanguageModel> = []

    mutating func setEnabled(_ isEnabled: Bool, name: String) {
        if isEnabled {
            guard !enabled.contains(where: { $0.name == name }) else { return }
            if let existing = unavailable.first(where: { $0.name == name }) {
                unavailable.remove(existing)
                enabled.insert(existing)
            } else {
                enabled.insert(LanguageModel(name: name))
            }
        } else {
            enabled = enabled.filter { $0.name != name }
            unavailable = unavailable.filter { $0.name != name }
        }
    }

    mutating func validate(against available: Set<String>) {
        let chosen = enabled.union(unavailable)
        enabled = chosen.filter { available.contains($0.name) }
        unavailable = chosen.filter { !available.contains($0.name) }
    }
}
