import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: ProviderStore
    @State private var draft: AppSettings
    @State private var errorMessage: String?
    @State private var showsPhone = false
    @State private var isConfirmingReset = false
    @FocusState private var isTyping: Bool

    init(saved: AppSettings) {
        _draft = State(initialValue: saved)
    }

    var body: some View {
        Form {
            if let errorMessage {
                Section {
                    InlineError(message: errorMessage) { self.errorMessage = nil }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            backendSection
            defaultsSection
            Section {
                PrimaryButton(title: isSaved ? "Saved" : "Save", icon: isSaved ? "checkmark" : nil, action: save)
                    .disabled(isSaved)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            dataSection
            Section {
                LabeledContent("Version", value: Self.version)
                    .listRowBackground(DS.Palette.surface)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .animation(DS.Motion.fade, value: errorMessage)
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isTyping = false }
            }
        }
        .onChange(of: draft) { _ in errorMessage = nil }
        .confirmationDialog("Reset bundled providers?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive, action: store.resetBundled)
        } message: {
            Text("The demo providers go back to Resting as they first shipped. Providers you added stay as they are.")
        }
    }

    // MARK: Sections

    private var backendSection: some View {
        Section {
            HStack {
                TextField("https://api.example.com", text: $draft.endpointBaseURL)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .focused($isTyping)
                    .accessibilityLabel("Backend base URL")
                IconButton(title: "Copy backend URL", icon: "doc.on.doc") {
                    UIPasteboard.general.string = draft.endpointBaseURL.trimmed
                    store.toast = ToastItem("Backend URL copied", style: .success)
                }
                .disabled(draft.endpointBaseURL.isBlank)
            }
            .listRowBackground(DS.Palette.surface)
        } header: {
            SectionHeader(title: "Backend base URL")
        } footer: {
            Text("Added in front of endpoints that start with \"/\".")
        }
    }

    private var defaultsSection: some View {
        Section {
            TextField("example.com", text: $draft.emailDomain)
                .keyboardType(.URL)
                .focused($isTyping)
                .frame(minHeight: DS.Size.tapTarget)
                .accessibilityLabel("Default email domain")
                .listRowBackground(DS.Palette.surface)
            HStack {
                Group {
                    if showsPhone {
                        TextField("Phone", text: $draft.phone)
                    } else {
                        SecureField("Phone", text: $draft.phone)
                    }
                }
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .focused($isTyping)
                .accessibilityLabel("Default phone")
                IconButton(
                    title: showsPhone ? "Hide phone" : "Show phone",
                    icon: showsPhone ? "eye.slash" : "eye"
                ) { showsPhone.toggle() }
            }
            .listRowBackground(DS.Palette.surface)
        } header: {
            SectionHeader(title: "Default email domain and phone")
        } footer: {
            Text("Kept on this device. Checks and exports never include them.")
        }
    }

    private var dataSection: some View {
        Section {
            ShareLink(
                item: ExportFile(name: "provider-hub-export.json", content: store.exportDocument),
                preview: SharePreview("Provider Hub data")
            ) {
                Label("Export data", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: DS.Size.tapTarget, alignment: .leading)
            }
            .listRowBackground(DS.Palette.surface)
            Button(role: .destructive) { isConfirmingReset = true } label: {
                Label("Reset bundled providers", systemImage: "arrow.counterclockwise")
                    .foregroundColor(DS.Palette.danger)
                    .frame(maxWidth: .infinity, minHeight: DS.Size.tapTarget, alignment: .leading)
            }
            .listRowBackground(DS.Palette.surface)
        } header: {
            SectionHeader(title: "Data")
        } footer: {
            Text("The export has every provider and check, but not these settings.")
        }
    }

    // MARK: Saving

    private var isSaved: Bool { draft.normalized() == store.settings }

    private func save() {
        isTyping = false
        do {
            try store.save(draft)
            draft = store.settings
            store.toast = ToastItem("Settings saved", style: .success)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static let version: String = {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }()
}

private struct IconButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .labelStyle(.iconOnly)
                .frame(width: DS.Size.tapTarget, height: DS.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}
