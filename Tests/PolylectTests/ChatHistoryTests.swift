import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif
import Testing
@testable import Polylect

private final class MemoryHistoryStore: ChatHistoryStoring {
    var history = ChatHistory()
    var failLoad = false
    var failSave = false

    func load() throws -> ChatHistory {
        if failLoad { throw CocoaError(.fileReadUnknown) }
        return history
    }

    func save(_ history: ChatHistory) throws {
        if failSave { throw CocoaError(.fileWriteUnknown) }
        self.history = history
    }
}

private struct EchoChatService: ChatServicing {
    func reply(to messages: [Message], model: LanguageModel) async throws -> String {
        "Reply to " + (messages.last?.content ?? "")
    }
}

private actor PendingChatService: ChatServicing {
    private(set) var requests: [[Message]] = []
    private(set) var requestedModels: [LanguageModel] = []
    private var replies: [Int: CheckedContinuation<String, Error>] = [:]
    private var waiters: [(Int, CheckedContinuation<Void, Never>)] = []

    func reply(to messages: [Message], model: LanguageModel) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let index = requests.count
            requests.append(messages)
            requestedModels.append(model)
            replies[index] = continuation
            let ready = waiters.filter { $0.0 <= requests.count }
            waiters.removeAll { $0.0 <= requests.count }
            for (_, waiter) in ready { waiter.resume() }
        }
    }

    func waitForRequests(_ count: Int) async {
        if requests.count >= count { return }
        await withCheckedContinuation { waiters.append((count, $0)) }
    }

    func finish(_ index: Int, with reply: String) {
        replies.removeValue(forKey: index)?.resume(returning: reply)
    }
}

@Suite @MainActor
struct ChatHistoryTests {
    @Test func modelSelectionIsRestoredPerChat() async {
        let store = MemoryHistoryStore()
        let firstModel = LanguageModel(name: "a")
        let secondModel = LanguageModel(name: "b")
        let connections = [APISettings(models: .init(enabled: [firstModel, secondModel]))]
        let chat = ChatViewModel(service: EchoChatService(), historyStore: store)
        chat.configureModels(connections: connections)
        chat.input = "First"
        await chat.sendMessage()
        let first = chat.selectedConversationID!
        chat.selectedModelID = secondModel.id
        chat.newChat()
        #expect(chat.selectedModelID == secondModel.id)
        chat.selectedModelID = firstModel.id
        chat.input = "Second"
        await chat.sendMessage()
        let second = chat.selectedConversationID!
        chat.selectConversation(first)
        #expect(chat.selectedModelID == secondModel.id)

        let restored = ChatViewModel(service: EchoChatService(), historyStore: store)
        restored.configureModels(connections: connections)
        #expect(restored.selectedModelID == secondModel.id)
        restored.selectConversation(second)
        #expect(restored.selectedModelID == firstModel.id)
        restored.configureModels(connections: [APISettings(models: .init(enabled: [secondModel]))])
        #expect(restored.selectedModelID == secondModel.id)
    }

    @Test func savesAndRestoresSelectedChat() async {
        let store = MemoryHistoryStore()
        let model = ChatViewModel(service: EchoChatService(), historyStore: store)
        model.configureModels(connections: [APISettings(models: .init(enabled: [LanguageModel(name: "test-model")]))])
        model.input = "First question"
        await model.sendMessage()
        let first = model.selectedConversationID!
        model.newChat()
        model.input = "Second question"
        await model.sendMessage()
        let second = model.selectedConversationID!
        model.selectConversation(first)

        let restored = ChatViewModel(service: EchoChatService(), historyStore: store)
        #expect(restored.selectedConversationID == first)
        #expect(restored.messages.map(\.content) == ["First question", "Reply to First question"])
        #expect(restored.orderedConversations.first?.id == second)
        #expect(restored.conversations.count == 2)
        restored.selectConversation(second)
        #expect(restored.messages.first?.content == "Second question")
    }

    @Test func switchedChatUsesItsOwnContextAndReceivesItsOwnReply() async {
        let store = MemoryHistoryStore()
        let service = PendingChatService()
        let model = ChatViewModel(service: service, historyStore: store)
        model.configureModels(connections: [APISettings(models: .init(enabled: [LanguageModel(name: "test-model")]))])
        let first = model.selectedConversationID!
        model.input = "One"
        let firstSend = Task { await model.sendMessage() }
        await service.waitForRequests(1)
        model.newChat()
        let second = model.selectedConversationID!
        model.input = "Two"
        let secondSend = Task { await model.sendMessage() }
        await service.waitForRequests(2)
        let requests = await service.requests
        let requestedModels = await service.requestedModels
        #expect(requestedModels.map(\.id) == [model.selectedModel!.id, model.selectedModel!.id])
        #expect(requests.map { $0.map(\.content) } == [["One"], ["Two"]])
        await service.finish(0, with: "Answer one")
        await firstSend.value
        #expect(model.selectedConversationID == second)
        #expect(model.messages.map(\.content) == ["Two"])
        await service.finish(1, with: "Answer two")
        await secondSend.value
        model.selectConversation(first)
        #expect(model.messages.map(\.content) == ["One", "Answer one"])
        model.input = "Follow-up"
        let followUp = Task { await model.sendMessage() }
        await service.waitForRequests(3)
        let updatedRequests = await service.requests
        #expect(updatedRequests[2].map(\.content) == ["One", "Answer one", "Follow-up"])
        await service.finish(2, with: "Follow-up answer")
        await followUp.value
    }

    @Test func deletedChatDoesNotReturnWhenReplyFinishes() async {
        let store = MemoryHistoryStore()
        let service = PendingChatService()
        let model = ChatViewModel(service: service, historyStore: store)
        model.configureModels(connections: [APISettings(models: .init(enabled: [LanguageModel(name: "test-model")]))])
        let id = model.selectedConversationID!
        model.input = "Question"
        let send = Task { await model.sendMessage() }
        await service.waitForRequests(1)
        model.deleteConversation(id)
        await service.finish(0, with: "Late answer")
        await send.value
        #expect(!model.conversations.contains { $0.id == id })
        #expect(store.history.conversations.isEmpty)
        #expect(model.messages.isEmpty)
    }

    @Test func draftsRenameAndDelete() async {
        let store = MemoryHistoryStore()
        let model = ChatViewModel(service: EchoChatService(), historyStore: store)
        model.configureModels(connections: [APISettings(models: .init(enabled: [LanguageModel(name: "test-model")]))])
        let first = model.selectedConversationID!
        model.input = "  A question  "
        await model.sendMessage()
        model.input = "Draft"
        model.newChat()
        let empty = model.selectedConversationID!
        model.input = "Another draft"
        model.selectConversation(first)
        #expect(model.input == "Draft")
        model.renameConversation(first, title: "  Saved title  ")
        #expect(store.history.conversations.first?.title == "Saved title")
        #expect(store.history.conversations.count == 1)
        model.selectConversation(empty)
        #expect(model.input == "Another draft")
        model.deleteConversation(empty)
        #expect(model.selectedConversationID == first)
        model.deleteConversation(first)
        #expect(model.messages.isEmpty)
        #expect(store.history.conversations.isEmpty)
    }

    @Test func storageFailuresAreVisibleAndRecoverable() async {
        let store = MemoryHistoryStore()
        store.failLoad = true
        let model = ChatViewModel(service: EchoChatService(), historyStore: store)
        model.configureModels(connections: [APISettings(models: .init(enabled: [LanguageModel(name: "test-model")]))])
        #expect(model.isHistoryLoadBlocked)
        #expect(model.storageError != nil)
        model.newChat()
        #expect(model.conversations.isEmpty)
        store.failLoad = false
        model.loadHistory()
        #expect(!model.isHistoryLoadBlocked)
        store.failSave = true
        model.input = "Question"
        await model.sendMessage()
        #expect(model.storageError != nil)
        #expect(model.messages.count == 2)
        store.failSave = false
        model.saveHistory()
        #expect(model.storageError == nil)
        #expect(store.history.conversations.first?.messages.count == 2)
    }

    @Test func sqliteStorePersistsChangesAcrossReopens() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("history.sqlite3")
        let first = Message(content: "First", sender: 0, createdAt: Date(timeIntervalSince1970: 20))
        let second = Message(content: "Second", sender: 1, createdAt: Date(timeIntervalSince1970: 10))
        let modelID = UUID()
        var chat = Conversation(title: "Saved", messages: [first, second], selectedModelID: modelID)

        do {
            let store = SQLiteChatHistoryStore(databaseURL: databaseURL)
            #expect(try store.load().conversations.isEmpty)
            try store.save(ChatHistory(conversations: [chat], selectedConversationID: chat.id))
        }

        do {
            let store = SQLiteChatHistoryStore(databaseURL: databaseURL)
            let history = try store.load()
            #expect(history.selectedConversationID == chat.id)
            #expect(history.conversations.first?.id == chat.id)
            #expect(history.conversations.first?.selectedModelID == modelID)
            #expect(history.conversations.first?.messages.map(\.id) == [first.id, second.id])

            chat.title = "Renamed"
            chat.selectedModelID = nil
            chat.messages.append(Message(content: "Third", sender: 0))
            try store.save(ChatHistory(conversations: [chat], selectedConversationID: chat.id))
        }

        do {
            let store = SQLiteChatHistoryStore(databaseURL: databaseURL)
            let history = try store.load()
            #expect(history.conversations.first?.title == "Renamed")
            #expect(history.conversations.first?.selectedModelID == nil)
            #expect(history.conversations.first?.messages.map(\.content) == ["First", "Second", "Third"])
            try store.save(ChatHistory())
        }

        let store = SQLiteChatHistoryStore(databaseURL: databaseURL)
        let history = try store.load()
        #expect(history.conversations.isEmpty)
        #expect(history.selectedConversationID == nil)
    }

    @Test func sqliteStoreMigratesExistingConversations() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("history.sqlite3")
        let id = UUID()
        var database: OpaquePointer?
        #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
        guard let database else { return }
        let result = sqlite3_exec(database, """
            CREATE TABLE conversations (
                id TEXT PRIMARY KEY NOT NULL, title TEXT NOT NULL,
                created_at REAL NOT NULL, updated_at REAL NOT NULL, position INTEGER NOT NULL
            );
            INSERT INTO conversations VALUES ('\(id.uuidString)', 'Existing', 0, 0, 0);
            """, nil, nil, nil)
        sqlite3_close(database)
        #expect(result == SQLITE_OK)

        let store = SQLiteChatHistoryStore(databaseURL: url)
        var history = try store.load()
        #expect(history.conversations.first?.id == id)
        #expect(history.conversations.first?.selectedModelID == nil)
        let modelID = UUID()
        history.conversations[0].selectedModelID = modelID
        try store.save(history)
        #expect(try store.load().conversations.first?.selectedModelID == modelID)
    }
}

extension ChatHistoryTests {
    @Test func selectorTracksEnabledModelsPerConnection() {
        let chat = ChatViewModel(service: EchoChatService(), historyStore: MemoryHistoryStore())
        let first = APISettings(models: .init(enabled: [LanguageModel(name: "a")], unavailable: [LanguageModel(name: "b")]))
        var second = APISettings(models: .init(enabled: [LanguageModel(name: "a")]))
        chat.configureModels(connections: [first, second])
        #expect(chat.availableModels.map(\.name) == ["a", "a"])
        let firstID = first.enabledModels.first!.id
        let secondID = second.enabledModels.first!.id
        #expect(firstID != secondID)
        chat.selectedModelID = secondID
        second.name = "Renamed"
        chat.configureModels(connections: [first, second])
        #expect(chat.selectedModelID == secondID)
        #expect(chat.modelConnectionNames[secondID] == "Renamed")
        second.models?.enabled.removeAll()
        chat.configureModels(connections: [first, second])
        #expect(chat.selectedModelID == firstID)
        chat.configureModels(connections: [second])
        #expect(chat.selectedModel == nil)
    }
}
