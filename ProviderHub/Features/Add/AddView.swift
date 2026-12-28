import SwiftUI

struct AddView: View {
    @EnvironmentObject private var state: ProviderStore
    @EnvironmentObject private var router: Router
    @State private var text = ""
    @State private var parsed: [ProviderSpec] = []
    @State private var errorMessage: String?
    @State private var addedCount = 0
    @FocusState private var isEditing: Bool

    private static let example = """
    {
      "id": "example-site",
      "name": "Example Site",
      "mode": "automated",
      "endpoint": "/check"
    }
    """

    var body: some View {
        NavigationStack {
            Form {
                editorSection
                if !parsed.isEmpty { saveSection }
                ForEach(parsed) { spec in
                    if let warning = spec.warning {
                        Section {
                            Label("\(spec.name): \(warning)", systemImage: "exclamationmark.triangle")
                                .font(.subheadline)
                                .foregroundColor(.orange)
                        }
                    }
                    Section { SpecCard(spec: spec) }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Add")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isEditing = false }
                }
            }
            // A preview must always match the text above it.
            .onChange(of: text) { newText in
                parsed = []
                errorMessage = nil
                if !newText.isEmpty { addedCount = 0 }
            }
        }
    }

    private var editorSection: some View {
        Section {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.octagon.fill")
                    .font(.subheadline)
                    .foregroundColor(.red)
                    .listRowBackground(Color.red.opacity(0.12))
            }
            if addedCount > 0 {
                HStack {
                    Label(
                        addedCount == 1 ? "Added 1 provider" : "Added \(addedCount) providers",
                        systemImage: "checkmark.circle.fill"
                    )
                    .foregroundColor(.green)
                    Spacer()
                    Button("View") { router.tab = .resting }
                }
                .listRowBackground(Color.green.opacity(0.12))
            }
            TextEditor(text: $text)
                .font(.callout.monospaced())
                .frame(minHeight: 200)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isEditing)
                .accessibilityLabel("Provider JSON")
            HStack {
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    DispatchQueue.main.async { text = pasted }
                }
                .labelStyle(.titleAndIcon)
                Spacer()
                if text.isEmpty {
                    Button("Use example") { text = Self.example }
                } else {
                    Button("Clear", role: .destructive) { text = "" }
                }
            }
            .buttonStyle(.borderless)
            Button("Parse", action: parse)
                .frame(maxWidth: .infinity)
                .font(.body.weight(.semibold))
                .disabled(text.isBlank)
        } header: {
            Text("Provider JSON")
        } footer: {
            Text("One provider object, or an array of them.")
        }
    }

    private var saveSection: some View {
        Section {
            Button(action: save) {
                Text(parsed.count == 1 ? "Save to Resting" : "Save \(parsed.count) to Resting")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private func parse() {
        isEditing = false
        do {
            parsed = try state.parse(text)
            errorMessage = nil
        } catch {
            parsed = []
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        do {
            try state.add(parsed)
            addedCount = parsed.count
            text = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
