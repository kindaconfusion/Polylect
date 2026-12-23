import SwiftUI

struct ChatComposer: View {
    @Binding var input: String
    @Binding var selectedModel: ChatModel?
    var inputFocused: FocusState<Bool>.Binding
    let availableModels: [ChatModel]
    let isLoadingModels: Bool
    let modelLoadError: String?
    let onReloadModels: () -> Void
    let isSending: Bool
    let isBlocked: Bool
    let onSend: () -> Void

    private var modelLabel: String {
        if let selectedModel { return selectedModel.name }
        if isLoadingModels { return "Loading models…" }
        return modelLoadError == nil ? "Select model" : "Models unavailable"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("Message...", text: $input, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .foregroundStyle(.white)
                .padding(.top, 12)
                .disabled(isBlocked)
                .focused(inputFocused)

            HStack {
                Menu {
                    if let modelLoadError {
                        Text(modelLoadError)
                    } else if availableModels.isEmpty && !isLoadingModels {
                        Text("No models returned")
                    }
                    if !availableModels.isEmpty {
                        Picker("Model", selection: $selectedModel) {
                            ForEach(availableModels) { model in
                                Text("\(model.name) · \(model.connectionName)").tag(Optional(model))
                            }
                        }
                    }
                    Button("Reload models", action: onReloadModels)
                        .disabled(isLoadingModels)
                } label: {
                    HStack(spacing: 5) {
                        Text(modelLabel)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .menuIndicator(.hidden)
                .accessibilityLabel("Model")
                .accessibilityValue(modelLabel)
                .disabled(isBlocked)

                Spacer()

                Button(action: onSend) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.white.opacity(0.18), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isSending || isBlocked || selectedModel == nil ||
                          input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send message")
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
