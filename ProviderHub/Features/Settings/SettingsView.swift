import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: ProviderStore
    @State private var draft: AppSettings
    @State private var errorMessage: String?
    @FocusState private var isEditing: Bool

    init(saved: AppSettings) {
        _draft = State(initialValue: saved)
    }

    var body: some View {
        Form {
            Section {
                TextField("https://api.example.com", text: $draft.endpointBaseURL)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .focused($isEditing)
                    .accessibilityLabel("Endpoint base URL")
            } header: {
                Text("Endpoint base URL")
            } footer: {
                Text("Used for endpoints that start with \"/\".")
            }
            Section {
                TextField("example.com", text: $draft.emailDomain)
                    .keyboardType(.URL)
                    .focused($isEditing)
                    .accessibilityLabel("Email domain")
                TextField("+1 555 010 0000", text: $draft.phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .focused($isEditing)
                    .accessibilityLabel("Phone")
            } header: {
                Text("Email domain and phone")
            } footer: {
                Text("Kept on this device for your reference. Checks never send them.")
            }
            Section {
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.octagon.fill")
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
                Button(isSaved ? "Saved" : "Save", action: save)
                    .frame(maxWidth: .infinity)
                    .font(.body.weight(.semibold))
                    .disabled(isSaved)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isEditing = false }
            }
        }
        .onChange(of: draft) { _ in errorMessage = nil }
    }

    private var isSaved: Bool { draft.normalized() == state.settings }

    private func save() {
        isEditing = false
        do {
            try state.save(draft)
            draft = state.settings
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
