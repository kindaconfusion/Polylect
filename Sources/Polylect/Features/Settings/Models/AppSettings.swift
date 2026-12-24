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

    var enabledModels: Set<String> {
        models?.enabled ?? []
    }
}

struct ModelPreferences: Codable, Equatable {
    var enabled: Set<String> = []
    var unavailable: Set<String> = []

    mutating func validate(against available: Set<String>) {
        let chosen = enabled.union(unavailable)
        enabled = chosen.intersection(available)
        unavailable = chosen.subtracting(available)
    }
}
