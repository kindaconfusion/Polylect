import Foundation

protocol SettingsStoring {
    func load() throws -> AppSettings
    func save(_ settings: AppSettings) throws
    func reset() throws
}

struct FileSettingsStore: SettingsStoring {
    var fileURL: URL?

    private func settingsURL() throws -> URL {
        if let fileURL { return fileURL }
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        return directory.appendingPathComponent("Polylect", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    func load() throws -> AppSettings {
        let url = try settingsURL()
        do {
            return try JSONDecoder().decode(AppSettings.self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return AppSettings()
        }
    }

    func save(_ settings: AppSettings) throws {
        let url = try settingsURL()
        let data = try JSONEncoder().encode(settings)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    func reset() throws {
        let url = try settingsURL()
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            // The settings are already at their defaults.
        }
    }
}
