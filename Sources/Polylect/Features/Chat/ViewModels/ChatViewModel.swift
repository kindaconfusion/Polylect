import Foundation
import Observation

@MainActor
@Observable
final class ChatViewModel {
    private let injectedService: (any ChatServicing)?
    private var modelServices: [UUID: any ChatServicing] = [:]
    private let historyStore: any ChatHistoryStoring
    private(set) var conversations: [Conversation] = []
    private(set) var selectedConversationID: UUID?
    private var drafts: [UUID: String] = [:]
    private var sendingIDs: Set<UUID> = []
    private var errors: [UUID: String] = [:]
    private(set) var storageError: String?
    private(set) var isHistoryLoadBlocked = false

    private(set) var availableModels: [LanguageModel] = []
    private(set) var modelConnectionNames: [UUID: String] = [:]
    private var defaultModelID: UUID?

    var selectedModelID: UUID? {
        get {
            let savedID = conversations.first { $0.id == selectedConversationID }?.selectedModelID
            if let savedID, availableModels.contains(where: { $0.id == savedID }) { return savedID }
            return defaultModelID
        }
        set {
            defaultModelID = newValue
            guard let index = conversations.firstIndex(where: { $0.id == selectedConversationID }),
                  conversations[index].selectedModelID != newValue else { return }
            conversations[index].selectedModelID = newValue
            saveHistory()
        }
    }

    var selectedModel: LanguageModel? {
        availableModels.first { $0.id == selectedModelID }
    }

    init(service: (any ChatServicing)? = nil, historyStore: any ChatHistoryStoring) {
        self.injectedService = service
        self.historyStore = historyStore
        loadHistory()
    }

    var orderedConversations: [Conversation] {
        conversations.sorted {
            if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    var messages: [Message] {
        conversations.first { $0.id == selectedConversationID }?.messages ?? []
    }

    var input: String {
        get { selectedConversationID.flatMap { drafts[$0] } ?? "" }
        set {
            if let id = selectedConversationID { drafts[id] = newValue }
        }
    }

    var isSending: Bool {
        selectedConversationID.map { sendingIDs.contains($0) } ?? false
    }

    var errorMessage: String? {
        selectedConversationID.flatMap { errors[$0] }
    }

    func loadHistory() {
        do {
            let history = try historyStore.load()
            conversations = history.conversations
            if let id = history.selectedConversationID,
               conversations.contains(where: { $0.id == id }) {
                selectedConversationID = id
            } else if history.selectedConversationID != nil,
                      let latest = orderedConversations.first {
                selectedConversationID = latest.id
            } else {
                let empty = Conversation()
                conversations.append(empty)
                selectedConversationID = empty.id
            }
            isHistoryLoadBlocked = false
            storageError = nil
        } catch {
            isHistoryLoadBlocked = true
            storageError = "Could not load chat history: \(error.localizedDescription)"
        }
    }

    func newChat() {
        guard !isHistoryLoadBlocked else { return }
        if let current = conversations.first(where: { $0.id == selectedConversationID }),
           current.messages.isEmpty, input.isEmpty {
            return
        }
        let conversation = Conversation(selectedModelID: selectedModelID)
        conversations.append(conversation)
        selectedConversationID = conversation.id
        saveHistory()
    }

    func selectConversation(_ id: UUID) {
        guard !isHistoryLoadBlocked, conversations.contains(where: { $0.id == id }) else { return }
        if let previous = selectedConversationID, previous != id,
           drafts[previous, default: ""].isEmpty {
            conversations.removeAll { $0.id == previous && $0.messages.isEmpty }
            drafts.removeValue(forKey: previous)
        }
        selectedConversationID = id
        saveHistory()
    }

    func renameConversation(_ id: UUID, title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isHistoryLoadBlocked, !title.isEmpty,
              let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].title = title
        saveHistory()
    }

    func deleteConversation(_ id: UUID) {
        guard !isHistoryLoadBlocked else { return }
        conversations.removeAll { $0.id == id }
        drafts.removeValue(forKey: id)
        errors.removeValue(forKey: id)
        sendingIDs.remove(id)
        if selectedConversationID == id {
            if let latest = orderedConversations.first {
                selectedConversationID = latest.id
            } else {
                let empty = Conversation()
                conversations.append(empty)
                selectedConversationID = empty.id
            }
        }
        saveHistory()
    }

    func saveHistory() {
        guard !isHistoryLoadBlocked else { return }
        let saved = conversations.filter { !$0.messages.isEmpty }
        let selected = selectedConversationID.flatMap { id in
            saved.contains { $0.id == id } ? id : nil
        }
        do {
            try historyStore.save(ChatHistory(conversations: saved, selectedConversationID: selected))
            storageError = nil
        } catch {
            storageError = "Could not save chat history: \(error.localizedDescription)"
        }
    }

    func configureModels(connections: [APISettings]) {
        let previousSelection = defaultModelID
        modelServices = [:]
        modelConnectionNames = [:]
        availableModels = connections.flatMap { connection -> [LanguageModel] in
            guard !connection.enabledModels.isEmpty,
                  let service = injectedService ?? ChatService.configured(for: connection) else { return [] }
            let name = connection.name.isEmpty ? (URLComponents(string: connection.URL)?.host ?? "API") : connection.name
            let models = connection.enabledModels.sorted { $0.name < $1.name }
            for model in models {
                modelServices[model.id] = service
                modelConnectionNames[model.id] = name
            }
            return models
        }
        defaultModelID = availableModels.first { $0.id == previousSelection }?.id ?? availableModels.first?.id
    }

    func sendMessage() async {
        let content = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isHistoryLoadBlocked, !content.isEmpty,
              let model = selectedModel,
              let service = modelServices[model.id],
              let id = selectedConversationID, !sendingIDs.contains(id),
              let index = conversations.firstIndex(where: { $0.id == id }) else { return }

        sendingIDs.insert(id)
        errors.removeValue(forKey: id)
        conversations[index].selectedModelID = model.id
        if conversations[index].messages.isEmpty, conversations[index].title == "New chat" {
            let singleLine = content.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            conversations[index].title = String(singleLine.prefix(48))
        }
        conversations[index].messages.append(Message(content: content, sender: 0))
        conversations[index].updatedAt = Date()
        drafts.removeValue(forKey: id)
        let context = conversations[index].messages
        saveHistory()
        defer { sendingIDs.remove(id) }

        do {
            let reply = try await service.reply(to: context, model: model)
            guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
            conversations[index].messages.append(Message(content: reply, sender: 1))
            conversations[index].updatedAt = Date()
            saveHistory()
        } catch {
            if conversations.contains(where: { $0.id == id }) {
                errors[id] = error.localizedDescription
            }
        }
    }
}
