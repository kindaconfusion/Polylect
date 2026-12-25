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

    @Test func editorSelectsConnectionByIDAndResetsDraftIdentity() throws {
        let store = MemorySettingsStore()
        let first = APISettings(name: "Same name", URL: "https://first.example")
        let second = APISettings(name: "Same name", URL: "https://second.example")
        store.settings.APIs = [first, second]
        let model = SettingsViewModel(settingsStore: store)

        let firstSession = try #require(model.editor(for: first.id))
        let secondSession = try #require(model.editor(for: second.id))
        #expect(firstSession.connection == first)
        #expect(secondSession.connection == second)
        #expect(firstSession.id != secondSession.id)

        var edited = secondSession.connection
        edited.name = "Updated second"
        #expect(model.saveConnection(edited))
        let reopened = try #require(model.editor(for: second.id))
        #expect(reopened.connection == edited)
        #expect(reopened.id != secondSession.id)
        #expect(store.settings.APIs == [first, edited])

        model.deleteConnection(second.id)
        #expect(model.editor(for: second.id) == nil)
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

extension SettingsTests {
    @Test func modelPreferencesSurviveRefreshAndJSON() throws {
        var connection = APISettings()
        let legacy = try JSONEncoder().encode(connection)
        let decoded = try JSONDecoder().decode(APISettings.self, from: legacy)
        #expect(decoded.enabledModels.isEmpty)

        let a = LanguageModel(name: "a")
        let b = LanguageModel(name: "b")
        connection.models = ModelPreferences(enabled: [a, b])
        connection.models?.validate(against: ["a", "new"])
        let data = try JSONEncoder().encode(connection)
        var restored = try JSONDecoder().decode(APISettings.self, from: data)
        #expect(restored.enabledModels == [a])
        #expect(restored.models?.unavailable == [b])
        restored.models?.validate(against: [])
        #expect(restored.enabledModels.isEmpty)
        restored.models?.validate(against: ["a", "b", "new"])
        #expect(restored.enabledModels == [a, b])
        restored.models?.validate(against: ["a"])
        restored.models?.unavailable.removeAll()
        restored.models?.validate(against: ["a", "b"])
        #expect(restored.enabledModels == [a])
    }

    @Test func modelIDsAreAssignedWhenEnabled() throws {
        var preferences = ModelPreferences()
        preferences.setEnabled(true, name: "a")
        let model = try #require(preferences.enabled.first)
        preferences.setEnabled(true, name: "a")
        #expect(preferences.enabled == [model])
        preferences.validate(against: [])
        #expect(preferences.unavailable == [model])
        preferences.validate(against: ["a"])
        #expect(preferences.enabled == [model])
        preferences.setEnabled(false, name: "a")
        #expect(preferences.enabled.isEmpty)
        preferences.setEnabled(true, name: "a")
        #expect(preferences.enabled.first?.id != model.id)
    }
}
