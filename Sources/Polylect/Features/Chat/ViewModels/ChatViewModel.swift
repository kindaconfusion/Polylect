import Foundation
import Observation

struct ChatModel: Identifiable, Hashable, Sendable {
    struct ID: Hashable, Sendable {
        let connection: UUID
        let name: String
    }

    let id: ID
    let connectionName: String
    var name: String { id.name }
}

@MainActor
@Observable
final class ChatViewModel {
    private let injectedService: (any ChatServicing)?
    private let injectedConnectionID = UUID()
    private var modelRequestID = UUID()
    private var modelServices: [UUID: any ChatServicing] = [:]
    private let historyStore: any ChatHistoryStoring
    private(set) var conversations: [Conversation] = []
    private(set) var selectedConversationID: UUID?
    private var drafts: [UUID: String] = [:]
    private var sendingIDs: Set<UUID> = []
    private var errors: [UUID: String] = [:]
    private(set) var storageError: String?
    private(set) var isHistoryLoadBlocked = false

    private(set) var availableModels: [ChatModel] = []
    var selectedModel: ChatModel?
    private(set) var isLoadingModels = false
    private(set) var modelLoadError: String?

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
        let conversation = Conversation()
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

    func loadModels(connections: [APISettings] = []) async {
        let requestID = UUID()
        modelRequestID = requestID
        let previousSelection = selectedModel?.id
        isLoadingModels = true
        modelLoadError = nil
        modelServices = [:]
        availableModels = []
        selectedModel = nil

        var sources: [(UUID, String, any ChatServicing)] = []
        var errors: [String] = []
        if let injectedService {
            sources.append((injectedConnectionID, "API", injectedService))
        }
        for connection in connections {
            let name = connection.name.isEmpty ? (URLComponents(string: connection.URL)?.host ?? "API") : connection.name
            if let service = ChatService.configured(for: connection) {
                sources.append((connection.id, name, service))
            } else {
                errors.append("\(name): Invalid API base URL.")
            }
        }

        let results = await withTaskGroup(of: (UUID, [ChatModel], String?).self) { group in
            for (id, name, service) in sources {
                group.addTask {
                    do {
                        let names = try await service.listModels()
                        let models = Set(names.filter { !$0.isEmpty }).map {
                            ChatModel(id: .init(connection: id, name: $0), connectionName: name)
                        }
                        return (id, models, models.isEmpty ? "\(name): No models returned." : nil)
                    } catch {
                        return (id, [], "\(name): \(error.localizedDescription)")
                    }
                }
            }
            var results: [UUID: ([ChatModel], String?)] = [:]
            for await (id, models, error) in group {
                results[id] = (models, error)
            }
            return results
        }

        guard modelRequestID == requestID else { return }
        isLoadingModels = false
        guard !Task.isCancelled else { return }

        for (id, _, service) in sources {
            guard let (models, error) = results[id] else { continue }
            modelServices[id] = service
            availableModels.append(contentsOf: models.sorted { $0.name < $1.name })
            if let error { errors.append(error) }
        }
        selectedModel = availableModels.first { $0.id == previousSelection } ?? availableModels.first
        if connections.isEmpty && injectedService == nil {
            modelLoadError = "Add an API connection in Settings."
        } else if !errors.isEmpty {
            modelLoadError = errors.joined(separator: "\n")
        }
    }

    func sendMessage() async {
        let content = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isHistoryLoadBlocked, !content.isEmpty,
              let model = selectedModel, let service = modelServices[model.id.connection],
              let id = selectedConversationID, !sendingIDs.contains(id),
              let index = conversations.firstIndex(where: { $0.id == id }) else { return }

        sendingIDs.insert(id)
        errors.removeValue(forKey: id)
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
            let reply = try await service.reply(to: context, model: model.name)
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
