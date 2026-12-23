import Foundation
import Testing
@testable import Polylect

private final class MemorySettingsStore: SettingsStoring {
    var settings = AppSettings()
    var failLoad = false
    var failSave = false
    var failReset = false

    func load() throws -> AppSettings {
        if failLoad { throw CocoaError(.fileReadUnknown) }
        return settings
    }

    func save(_ settings: AppSettings) throws {
        if failSave { throw CocoaError(.fileWriteUnknown) }
        self.settings = settings
    }

    func reset() throws {
        if failReset { throw CocoaError(.fileWriteUnknown) }
        settings = AppSettings()
    }
}

@Suite @MainActor
struct SettingsTests {
    @Test func savesEditsAndDeletesConnections() {
        let store = MemorySettingsStore()
        let model = SettingsViewModel(settingsStore: store)
        var connection = APISettings(name: "Example", URL: "https://example.com")
        #expect(model.saveConnection(connection))
        connection.name = "Updated"
        #expect(model.saveConnection(connection))
        #expect(store.settings.APIs.count == 1)
        #expect(store.settings.APIs.first?.name == "Updated")
        model.deleteConnection(connection.id)
        #expect(store.settings.APIs.isEmpty)
    }

    @Test func handlesStorageFailures() {
        let store = MemorySettingsStore()
        store.failLoad = true
        let model = SettingsViewModel(settingsStore: store)
        #expect(model.isLoadBlocked)
        #expect(!model.saveConnection(APISettings()))
        store.failLoad = false
        model.load()
        store.failSave = true
        #expect(!model.saveConnection(APISettings()))
        #expect(model.storageError != nil)
        #expect(model.settings.APIs.isEmpty)
    }

    @Test func fileStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FileSettingsStore(fileURL: directory.appendingPathComponent("settings.json"))
        #expect(try store.load().APIs.isEmpty)
        let connection = APISettings(name: "Example", URL: "https://example.com")
        try store.save(AppSettings(APIs: [connection]))
        #expect(try store.load().APIs.first?.id == connection.id)
    }

    @Test func resetRecoversFromBlockedLoad() {
        let store = MemorySettingsStore()
        store.settings.APIs = [APISettings(name: "Example")]
        store.failLoad = true
        let model = SettingsViewModel(settingsStore: store)
        store.failReset = true
        model.resetSettings()
        #expect(model.isLoadBlocked)
        #expect(model.storageError != nil)
        #expect(store.settings.APIs.count == 1)

        store.failReset = false
        model.resetSettings()
        #expect(!model.isLoadBlocked)
        #expect(model.storageError == nil)
        #expect(model.settings.APIs.isEmpty)
        #expect(store.settings.APIs.isEmpty)
    }

    @Test func fileResetRemovesUnreadableSettings() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("settings.json")
        try Data("invalid JSON".utf8).write(to: url)
        let store = FileSettingsStore(fileURL: url)
        try store.reset()
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(try store.load().APIs.isEmpty)
        try store.reset()
    }
}
