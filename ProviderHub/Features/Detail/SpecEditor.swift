import SwiftUI

/// Edits a provider's spec as JSON. Nothing changes until Save succeeds.
struct SpecEditor: View {
    let original: ProviderSpec
    let onSave: (ProviderSpec) -> Void

    @EnvironmentObject private var store: ProviderStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var initialText = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Space.s) {
                if let errorMessage {
                    InlineError(message: errorMessage) { self.errorMessage = nil }
                }
                JSONEditor(text: $text, label: "Provider JSON")
            }
            .padding(DS.Space.m)
            .animation(DS.Motion.fade, value: errorMessage)
            .background(DS.Palette.background.ignoresSafeArea())
            .navigationTitle("Edit JSON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(text == initialText)
                }
            }
        }
        // A swipe must not throw away edits.
        .interactiveDismissDisabled(text != initialText)
        .onAppear(perform: loadText)
    }

    private func loadText() {
        guard initialText.isEmpty else { return }
        do {
            initialText = try original.prettyJSON()
            text = initialText
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        do {
            let specs = try SpecParser.parse(text)
            guard specs.count == 1 else {
                throw SpecError(message: "Edit one provider here. Use the Add tab for several.")
            }
            try store.update(original.id, to: specs[0])
            onSave(specs[0])
            store.toast = ToastItem("Saved \(specs[0].name)", style: .success)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
