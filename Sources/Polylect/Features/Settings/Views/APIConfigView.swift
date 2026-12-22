import SwiftUI

struct APIConfigView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Text("API")
                .foregroundStyle(.secondary)
        }
        .navigationTitle("Placeholder Name")
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
