#if canImport(SwiftUI)
import SwiftUI

struct MessageList: View {
    let messages: [Message]
    @Binding var isToolbarHidden: Bool
    var onTap: () -> Void
    @State private var scrollPhase: ScrollPhase = .idle
    @State private var previousOffset: CGFloat?
    @State private var scrollDistance: CGFloat = 0

    private struct ScrollPosition: Equatable {
        let offset: CGFloat
        let canScroll: Bool
    }

    init(messages: [Message], isToolbarHidden: Binding<Bool>, onTap: @escaping () -> Void) {
        self.messages = messages
        _isToolbarHidden = isToolbarHidden
        self.onTap = onTap
    }

    var body: some View {
        ScrollView {
            ForEach(messages) { message in
                Text(message.content)
                    .padding()
                    .background {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(message.sender == 0 ? Color.blue : Color(white: 0.2))
                    }
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    .padding(message.sender == 0 ? .leading : .trailing, 32)
                    .frame(maxWidth: .infinity, alignment: message.sender == 0 ? .trailing : .leading)
            }
            .padding()
            .padding(.top, 48)
        }
        .scrollDismissesKeyboard(.interactively)
        .onScrollPhaseChange { _, phase in
            scrollPhase = phase
            if phase == .idle || phase == .tracking || phase == .animating {
                previousOffset = nil
                scrollDistance = 0
            }
        }
        .onScrollGeometryChange(for: ScrollPosition.self) { geometry in
            ScrollPosition(
                offset: max(0, geometry.contentOffset.y + geometry.contentInsets.top),
                canScroll: geometry.contentSize.height > geometry.containerSize.height
            )
        } action: { _, position in
            guard position.canScroll, position.offset > 0 else {
                isToolbarHidden = false
                previousOffset = nil
                scrollDistance = 0
                return
            }
            guard scrollPhase == .interacting || scrollPhase == .decelerating else {
                previousOffset = nil
                return
            }
            defer { previousOffset = position.offset }
            guard let previousOffset else { return }
            let delta = position.offset - previousOffset
            guard delta != 0 else { return }
            if (delta > 0 && scrollDistance < 0) || (delta < 0 && scrollDistance > 0) {
                scrollDistance = 0
            }
            scrollDistance += delta
            if scrollDistance > 24 {
                isToolbarHidden = true
                scrollDistance = 0
            } else if scrollDistance < -24 {
                isToolbarHidden = false
                scrollDistance = 0
            }
        }
        .onTapGesture(perform: onTap)
    }
}
#endif
