import SwiftUI

struct ChatComposer: View {
    @Binding var input: String
    var inputFocused: FocusState<Bool>.Binding
    let isSending: Bool
    let isBlocked: Bool
    let onSend: () -> Void

    var body: some View {
        HStack {
            TextField("Message...", text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .padding(12)
                .disabled(isBlocked)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
                .focused(inputFocused)

            Button {
                Task { onSend() }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(isSending || isBlocked ||
                      input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
