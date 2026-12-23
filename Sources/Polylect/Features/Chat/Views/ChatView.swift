import SwiftUI

struct ChatView: View {
    let connections: [APISettings]
    @State private var modelReload = 0
    let onSettings: () -> Void
    @State private var viewModel: ChatViewModel
    @State private var isSidebarOpen = false
    @State private var sidebarProgress: CGFloat = 0
    @State private var isDraggingSidebar = false
    @State private var isToolbarHidden = false
    @State private var dialog: ConversationDialog?
    @State private var renameTitle = ""
    @FocusState private var inputFocused: Bool

    private struct ModelRequest: Equatable {
        let connections: [APISettings]
        let reload: Int
    }

    private enum ConversationDialog {
        case rename(UUID)
        case delete(UUID)

        var title: String {
            switch self {
            case .rename: "Rename chat"
            case .delete: "Delete chat?"
            }
        }
    }

    private let sidebarShape = UnevenRoundedRectangle(
        topLeadingRadius: 0,
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 32,
        topTrailingRadius: 32,
        style: .continuous
    )

    init(viewModel: ChatViewModel, connections: [APISettings], onSettings: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.connections = connections
        self.onSettings = onSettings
    }

    var body: some View {
        GeometryReader { geometry in
            let sidebarWidth = min(300, geometry.size.width * 0.85)
            ZStack(alignment: .leading) {
                chatContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .simultaneousGesture(sidebarDrag(width: sidebarWidth, opening: true))
                    .accessibilityHidden(isSidebarOpen)

                if sidebarProgress > 0 || isSidebarOpen || isDraggingSidebar {
                    Color.black.opacity(0.25)
                        .opacity(sidebarProgress)
                        .ignoresSafeArea()
                        .onTapGesture { setSidebarOpen(false) }
                        .allowsHitTesting(isSidebarOpen && !isDraggingSidebar)
                        .accessibilityHidden(!isSidebarOpen)
                        .accessibilityLabel("Close sidebar")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { setSidebarOpen(false) }
                        .zIndex(1)
                }

                ChatSidebar(
                    conversations: viewModel.orderedConversations,
                    selectedID: viewModel.selectedConversationID,
                    isBlocked: viewModel.isHistoryLoadBlocked,
                    onClose: { setSidebarOpen(false) },
                    onNewChat: {
                        viewModel.newChat()
                        setSidebarOpen(false)
                    },
                    onSelect: { id in
                        viewModel.selectConversation(id)
                        setSidebarOpen(false)
                    },
                    onRename: { conversation in
                        renameTitle = conversation.title
                        dialog = .rename(conversation.id)
                    },
                    onDelete: { id in dialog = .delete(id) }
                )
                    .frame(width: sidebarWidth)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .background {
                        sidebarShape.fill(.clear)
                            .glassEffect(.regular, in: sidebarShape)
                            .ignoresSafeArea()
                    }
                    .shadow(color: .black.opacity(0.15), radius: 12, x: 4)
                    .offset(x: -sidebarWidth * (1 - sidebarProgress))
                    .simultaneousGesture(sidebarDrag(width: sidebarWidth, opening: false))
                    .allowsHitTesting(isSidebarOpen)
                    .accessibilityHidden(!isSidebarOpen)
                    .zIndex(2)

            }
        }
        .alert(dialog?.title ?? "", isPresented: Binding(
            get: { dialog != nil },
            set: { if !$0 { dialog = nil } }
        ), presenting: dialog) { presented in
            switch presented {
            case .rename(let id):
                TextField("Chat title", text: $renameTitle)
                Button("Save") { viewModel.renameConversation(id, title: renameTitle) }
                    .disabled(renameTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            case .delete(let id):
                Button("Delete", role: .destructive) { viewModel.deleteConversation(id) }
            }
            Button("Cancel", role: .cancel) { }
        } message: { presented in
            if case .delete = presented {
                Text("This chat will be permanently deleted from this device.")
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        #if os(macOS)
        .onExitCommand {
            if isSidebarOpen { setSidebarOpen(false) }
        }
        #endif
    }

    private func setSidebarOpen(_ isOpen: Bool) {
        isDraggingSidebar = false
        withAnimation(.easeOut(duration: 0.25)) {
            isSidebarOpen = isOpen
            sidebarProgress = isOpen ? 1 : 0
        }
    }

    private func sidebarDrag(width: CGFloat, opening: Bool) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                guard opening ? !isSidebarOpen : isSidebarOpen,
                      width > 0,
                      abs(value.translation.width) > abs(value.translation.height) else { return }
                if !isDraggingSidebar {
                    guard opening ? value.translation.width > 0 : value.translation.width < 0 else { return }
                }
                if opening && !isDraggingSidebar {
                    inputFocused = false
                }
                isDraggingSidebar = true
                let startingProgress: CGFloat = opening ? 0 : 1
                sidebarProgress = min(1, max(0, startingProgress + value.translation.width / width))
            }
            .onEnded { value in
                guard opening ? !isSidebarOpen : isSidebarOpen,
                      isDraggingSidebar, width > 0 else { return }
                let startingProgress: CGFloat = opening ? 0 : 1
                let projectedProgress = startingProgress + value.predictedEndTranslation.width / width
                setSidebarOpen(projectedProgress >= 0.5)
            }
    }

    private var chatContent: some View {
        ZStack {
            if let storageError = viewModel.storageError {
                VStack {
                    Text(storageError).foregroundStyle(.red)
                    Button("Retry history") {
                        if viewModel.isHistoryLoadBlocked {
                            viewModel.loadHistory()
                        } else {
                            viewModel.saveHistory()
                        }
                    }
                }
                .padding(.horizontal)
            }
            MessageList(messages: viewModel.messages, isToolbarHidden: $isToolbarHidden) {
                inputFocused = false
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposer(
                    input: $viewModel.input,
                    selectedModel: $viewModel.selectedModel,
                    inputFocused: $inputFocused,
                    availableModels: viewModel.availableModels,
                    isLoadingModels: viewModel.isLoadingModels,
                    modelLoadError: viewModel.modelLoadError,
                    onReloadModels: { modelReload += 1 },
                    isSending: viewModel.isSending,
                    isBlocked: viewModel.isHistoryLoadBlocked,
                    onSend: {
                        Task { await viewModel.sendMessage() }
                    }
                )
            }
            .task(id: ModelRequest(connections: connections, reload: modelReload)) {
                await viewModel.loadModels(connections: connections)
            }
            .zIndex(0)

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            chatToolbar
                .frame(maxHeight: .infinity, alignment: .top)
                .offset(y: isToolbarHidden ? -64 : 0)
                .opacity((isToolbarHidden ? 0 : 1) * (1 - sidebarProgress))
                .allowsHitTesting(!isToolbarHidden && sidebarProgress < 0.01)
                .accessibilityHidden(isToolbarHidden || isSidebarOpen || sidebarProgress > 0)
                .animation(.easeInOut(duration: 0.22), value: isToolbarHidden)
                .zIndex(2)
        }
    }

    private var chatToolbar: some View {
        HStack {
            toolbarButton("sidebar.left", label: "Open sidebar") {
                inputFocused = false
                setSidebarOpen(true)
            }
            Spacer()
            toolbarButton("gearshape", label: "Settings") {
                inputFocused = false
                onSettings()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    private func toolbarButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44)
                .glassEffect(.regular, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
