#if canImport(SwiftUI)
import SwiftUI

struct ChatSidebar: View {
    let conversations: [Conversation]
    let selectedID: UUID?
    let isBlocked: Bool
    let onClose: () -> Void
    let onNewChat: () -> Void
    let onSelect: (UUID) -> Void
    let onRename: (Conversation) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Chats").font(.title2.bold())
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel("Close sidebar")
            }

            Button(action: onNewChat) {
                Label("New chat", systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(isBlocked)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(conversations) { conversation in
                        let selected = conversation.id == selectedID
                        Button {
                            onSelect(conversation.id)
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
                            Button("Rename", systemImage: "pencil") { onRename(conversation) }
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                onDelete(conversation.id)
                            }
                        }
                        .accessibilityAction(named: Text("Rename")) { onRename(conversation) }
                        .accessibilityAction(named: Text("Delete")) { onDelete(conversation.id) }
                    }
                }
            }
            .disabled(isBlocked)
        }
        .padding(20)
    }
}
#endif
