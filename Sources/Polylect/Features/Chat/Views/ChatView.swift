import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel
    @State private var isSidebarOpen = false
    @State private var sidebarProgress: CGFloat = 0
    @State private var isDraggingSidebar = false
    @State private var dialog: ConversationDialog?
    @State private var renameTitle = ""
    @FocusState private var inputFocused: Bool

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

    init(viewModel: ChatViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        GeometryReader { geometry in
            let sidebarWidth = min(300, geometry.size.width * 0.85)
            ZStack(alignment: .leading) {
                chatContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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

                sidebar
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

                if !isSidebarOpen {
                    Color.clear
                        .frame(width: 20)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(sidebarDrag(width: sidebarWidth, opening: true))
                        .accessibilityHidden(true)
                        .zIndex(3)
                }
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
                guard width > 0,
                      abs(value.translation.width) > abs(value.translation.height) else { return }
                if opening && !isDraggingSidebar {
                    inputFocused = false
                }
                isDraggingSidebar = true
                let startingProgress: CGFloat = opening ? 0 : 1
                sidebarProgress = min(1, max(0, startingProgress + value.translation.width / width))
            }
            .onEnded { value in
                guard isDraggingSidebar, width > 0 else { return }
                let startingProgress: CGFloat = opening ? 0 : 1
                let projectedProgress = startingProgress + value.predictedEndTranslation.width / width
                setSidebarOpen(projectedProgress >= 0.5)
            }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Chats").font(.title2.bold())
                Spacer()
                Button {
                    setSidebarOpen(false)
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close sidebar")
            }
            Button {
                viewModel.newChat()
                setSidebarOpen(false)
            } label: {
                Label("New chat", systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(viewModel.isHistoryLoadBlocked)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(viewModel.orderedConversations) { conversation in
                        let selected = conversation.id == viewModel.selectedConversationID
                        Button {
                            viewModel.selectConversation(conversation.id)
                            setSidebarOpen(false)
                        } label: {
                            Text(conversation.title)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(selected ? Color.accentColor.opacity(0.18) : .clear,
                                            in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .contextMenu {
                            Button("Rename", systemImage: "pencil") {
                                renameTitle = conversation.title
                                dialog = .rename(conversation.id)
                            }
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                dialog = .delete(conversation.id)
                            }
                        }
                        .accessibilityAction(named: Text("Rename")) {
                            renameTitle = conversation.title
                            dialog = .rename(conversation.id)
                        }
                        .accessibilityAction(named: Text("Delete")) {
                            dialog = .delete(conversation.id)
                        }
                    }
                }
            }
            .disabled(viewModel.isHistoryLoadBlocked)
        }
        .padding(20)
    }

    private var chatContent: some View {

        ZStack {
            Button {
                setSidebarOpen(true)
                inputFocused = false
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.title2)
                }
                .frame(width: 44, height: 44)
                .glassEffect(.regular, in: Circle())
                .accessibilityLabel("Open sidebar")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 16)
                .zIndex(1)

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
            ScrollView {
                ForEach(viewModel.messages) { message in
                    Text(message.content)
                        .padding()
                        .background(message.sender == 0 ? Color.blue : Color(white: 0.2))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .frame(maxWidth: .infinity, alignment: message.sender == 0 ? .trailing : .leading)
                }
                .padding()
            }.zIndex(0)
            .scrollDismissesKeyboard(.interactively)
            .onTapGesture {
                inputFocused = false
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            HStack {
                TextField("Message...", text: $viewModel.input, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .padding(12)
                    .disabled(viewModel.isHistoryLoadBlocked)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
                    .focused($inputFocused)

                Button {
                    Task { await viewModel.sendMessage() }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isSending || viewModel.isHistoryLoadBlocked ||
                          viewModel.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send message")
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .zIndex(1)
        }
    }
}
