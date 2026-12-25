#if canImport(SwiftUI)
import SwiftUI

struct ConnectionButton: View {
    let connection: APISettings
    let onSelect: (UUID) -> Void
    var body: some View {
        Button {
            onSelect(connection.id)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "server.rack")
                    .font(.system(size: 18))
                    .frame(width: 36, height: 36)
                    .background(
                        .quaternary,
                        in: RoundedRectangle(cornerRadius: 10)
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(connection.name)
                        .font(.body)

                    Text("\(connection.enabledModels.count) enabled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .alignmentGuide(.listRowSeparatorLeading) { _ in
                0
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
#endif
