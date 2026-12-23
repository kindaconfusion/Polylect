import Foundation

struct AppSettings: Codable {
    var APIs: [APISettings] = []
}

struct APISettings: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var URL = ""
    var apiKey = ""
}
