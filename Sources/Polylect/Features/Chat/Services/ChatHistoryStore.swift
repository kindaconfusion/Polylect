import Foundation

protocol ChatHistoryStoring {
    func load() throws -> ChatHistory
    func save(_ history: ChatHistory) throws
}

struct FileChatHistoryStore: ChatHistoryStoring {
    var fileURL: URL?

    private func historyURL() throws -> URL {
        if let fileURL { return fileURL }
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        return directory.appendingPathComponent("Polylect", isDirectory: true)
            .appendingPathComponent("chat-history.json")
    }

    func load() throws -> ChatHistory {
        let url = try historyURL()
        do {
            return try JSONDecoder().decode(ChatHistory.self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return ChatHistory()
        }
    }

    func save(_ history: ChatHistory) throws {
        let url = try historyURL()
        let data = try JSONEncoder().encode(history)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }
}
