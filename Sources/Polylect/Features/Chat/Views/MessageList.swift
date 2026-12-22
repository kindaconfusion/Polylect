import SwiftUI

struct MessageList: View {
    let messages: [Message]
    var onTap: () -> Void

    var body: some View {
        ScrollView {
            ForEach(messages) { message in
                Text(message.content)
                    .padding()
                    .background(message.sender == 0 ? Color.blue : Color(white: 0.2))
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    .frame(maxWidth: .infinity, alignment: message.sender == 0 ? .trailing : .leading)
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .onTapGesture(perform: onTap)
    }
}
