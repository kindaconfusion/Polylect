import Foundation

struct AppSettings: Codable {
    var APIs: [APISettings] = []
}

struct APISettings: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var URL = ""
    var apiKey = ""
}
