import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel

    init(viewModel: ChatViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack {
                ScrollView {
                    ForEach(viewModel.messages) { message in
                        Text(message.content)
                            .padding()
                            .background(message.sender == 0 ? Color.blue : Color.gray)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                            .frame(maxWidth: .infinity, alignment: message.sender == 0 ? .trailing : .leading)
                    }
                    .padding()
                }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

                HStack {
                TextField("Message...", text: $viewModel.input, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)

                    Button {
                    Task { await viewModel.sendMessage() }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                    }
                .disabled(viewModel.isSending)
                }
                .padding()
            }
    }
}