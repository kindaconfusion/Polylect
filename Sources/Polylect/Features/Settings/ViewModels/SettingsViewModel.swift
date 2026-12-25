import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    private let settingsStore: any SettingsStoring
    private(set) var settings = AppSettings()
    private(set) var storageError: String?
    private(set) var isLoadBlocked = false

    init(settingsStore: any SettingsStoring) {
        self.settingsStore = settingsStore
        load()
    }

    func load() {
        do {
            settings = try settingsStore.load()
            isLoadBlocked = false
            storageError = nil
        } catch {
            isLoadBlocked = true
            storageError = "Could not load settings: \(error.localizedDescription)"
        }
    }

    func editor(for id: UUID) -> ConnectionEditorSession? {
        settings.APIs.first(where: { $0.id == id }).map {
            ConnectionEditorSession(connection: $0)
        }
    }

    @discardableResult
    func saveConnection(_ connection: APISettings) -> Bool {
        guard !isLoadBlocked else { return false }
        var updated = settings
        if let index = updated.APIs.firstIndex(where: { $0.id == connection.id }) {
            updated.APIs[index] = connection
        } else {
            updated.APIs.append(connection)
        }
        return save(updated)
    }

    func deleteConnection(_ id: UUID) {
        guard !isLoadBlocked else { return }
        var updated = settings
        updated.APIs.removeAll { $0.id == id }
        _ = save(updated)
    }

    func resetSettings() {
        do {
            try settingsStore.reset()
            settings = AppSettings()
            isLoadBlocked = false
            storageError = nil
        } catch {
            storageError = "Could not reset settings: \(error.localizedDescription)"
        }
    }

    private func save(_ updated: AppSettings) -> Bool {
        do {
            try settingsStore.save(updated)
            settings = updated
            storageError = nil
            return true
        } catch {
            storageError = "Could not save settings: \(error.localizedDescription)"
            return false
        }
    }
}
