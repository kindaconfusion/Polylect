import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel

    init(viewModel: ChatViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? ChatViewModel())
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

                HStack {
                    TextField("Message...", text: $viewModel.input)
                        .textFieldStyle(.roundedBorder)

                    Button {
                        viewModel.sendMessage()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                    }
                }
                .padding()
            }
    }
}