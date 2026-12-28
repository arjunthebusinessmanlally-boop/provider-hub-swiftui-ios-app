import SwiftUI

struct AddView: View {
    private enum Source: String, CaseIterable, Identifiable {
        case paste = "Paste JSON"
        case url = "URL"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @AppStorage("addDraft") private var draft = ""
    @AppStorage("addLastSaved") private var lastSaved = ""
    @AppStorage("addURL") private var address = ""
    @State private var source = Source.paste
    @State private var fetched = ""
    @State private var fetchTask: Task<Void, Never>?
    @State private var validation = Validation.empty
    @State private var errorMessage: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Space.m) {
                    Picker("Source", selection: $source) {
                        ForEach(Source.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if let errorMessage {
                        InlineError(message: errorMessage) { self.errorMessage = nil }
                    }
                    switch source {
                    case .paste: pasteCard
                    case .url: urlCard
                    }
                    ForEach(validation.specs) { SpecPreview(spec: $0) }
                    PrimaryButton(title: saveTitle, icon: "tray.and.arrow.down.fill", action: save)
                        .disabled(validation.specs.isEmpty)
                }
                .padding(DS.Space.m)
                .animation(DS.Motion.snappy, value: validation)
                .animation(DS.Motion.fade, value: errorMessage)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .overlay {
                if fetchTask != nil { LoadingOverlay(label: "Fetching spec") }
            }
            .navigationTitle("Add")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isTyping = false }
                }
            }
            .onChange(of: source) { _ in errorMessage = nil }
            // Restarts on every keystroke, so only a 300 ms pause gets validated.
            .task(id: ValidationInput(text: currentText, existing: store.entries.map(\.id))) {
                try? await Task.sleep(nanoseconds: 300_000_000)
                if !Task.isCancelled { validate() }
            }
        }
    }

    private var currentText: String { source == .paste ? draft : fetched }

    private var saveTitle: String {
        validation.specs.count > 1 ? "Save \(validation.specs.count) to Resting" : "Save to Resting"
    }

    // MARK: Paste

    private var pasteCard: some View {
        Card {
            SectionHeader(title: "Provider JSON", subtitle: "One provider, or an array of them.")
            JSONEditor(text: $draft, label: "Provider JSON")
                .focused($isTyping)
                .frame(height: DS.Size.editor)
            ValidationStatus(validation: validation)
            HStack(spacing: DS.Space.s) {
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    DispatchQueue.main.async { draft = pasted }
                }
                .buttonBorderShape(.capsule)
                Spacer()
                if !draft.isEmpty {
                    TextAction(title: "Clear") { draft = "" }
                } else if !lastSaved.isEmpty {
                    TextAction(title: "Use last") { draft = lastSaved }
                } else {
                    TextAction(title: "Use example") { draft = Self.example }
                }
            }
        }
    }

    // MARK: URL

    private var urlCard: some View {
        Card {
            SectionHeader(title: "JSON URL", subtitle: "A link that returns the raw JSON of a spec.")
            TextField("https://example.com/provider.json", text: $address)
                .font(DS.Typography.monoBody)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($isTyping)
                .onSubmit(fetch)
                .padding(.horizontal, DS.Space.s)
                .frame(minHeight: DS.Size.button)
                .background(
                    DS.Palette.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
                )
                .accessibilityLabel("JSON URL")
            SecondaryButton(title: "Fetch", icon: "arrow.down.circle", isLoading: fetchTask != nil, action: fetch)
                .disabled(address.isBlank)
            if !fetched.isEmpty {
                ValidationStatus(validation: validation)
                TextAction(title: "Edit this JSON") {
                    draft = fetched
                    source = .paste
                }
            }
        }
    }

    private func fetch() {
        guard fetchTask == nil, !address.isBlank else { return }
        isTyping = false
        errorMessage = nil
        fetched = ""
        fetchTask = Task {
            do {
                let text = try await SpecFetcher().fetch(address)
                if text.isBlank { throw SpecError(message: "That URL returned an empty file.") }
                fetched = text
            } catch {
                errorMessage = "Could not fetch: \(HTTP.describe(error))"
            }
            fetchTask = nil
        }
    }

    // MARK: Validate and save

    private func validate() {
        guard !currentText.isBlank else {
            validation = .empty
            return
        }
        do {
            validation = .valid(try store.parse(currentText))
        } catch {
            validation = .invalid(error.localizedDescription)
        }
    }

    private func save() {
        do {
            // Parse again: the text may have changed since the last validation.
            let specs = try store.parse(currentText)
            try store.add(specs)
            lastSaved = currentText
            if source == .paste { draft = "" } else { fetched = "" }
            validation = .empty
            errorMessage = nil
            isTyping = false
            let message = specs.count == 1 ? "\(specs[0].name) saved to Resting" : "\(specs.count) saved to Resting"
            store.toast = ToastItem(message, style: .success, actionTitle: "View") {
                if specs.count == 1 {
                    router.showProvider(specs[0].id, isActive: false)
                } else {
                    router.showResting()
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static let example = """
    {
      "id": "example-site",
      "name": "Example Site",
      "mode": "manual",
      "url": "https://example.com",
      "notes": "Opens the page so you can check it."
    }
    """
}

// MARK: - Validation

private struct ValidationInput: Hashable {
    let text: String
    let existing: [String]
}

private enum Validation: Equatable {
    case empty
    case valid([ProviderSpec])
    case invalid(String)

    var specs: [ProviderSpec] {
        if case .valid(let specs) = self { return specs }
        return []
    }
}

private struct ValidationStatus: View {
    let validation: Validation

    var body: some View {
        switch validation {
        case .empty:
            label("Checked as you type", icon: "circle.dashed", tint: DS.Palette.muted)
        case .valid(let specs):
            label(
                specs.count == 1 ? "Valid" : "Valid, \(specs.count) providers",
                icon: "checkmark.circle.fill",
                tint: DS.Palette.success
            )
        case .invalid(let message):
            label(message, icon: "xmark.circle.fill", tint: DS.Palette.danger)
        }
    }

    private func label(_ text: String, icon: String, tint: Color) -> some View {
        Label { Text(verbatim: text) } icon: { Image(systemName: icon).accessibilityHidden(true) }
            .font(DS.Typography.callout)
            .foregroundColor(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Pieces

private struct SpecPreview: View {
    let spec: ProviderSpec

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(verbatim: spec.name).font(DS.Typography.headline)
                    Text(verbatim: spec.id)
                        .font(DS.Typography.mono)
                        .foregroundColor(DS.Palette.muted)
                }
                Spacer(minLength: DS.Space.xs)
                ModeBadge(mode: spec.mode)
            }
            Text("\(count(spec.fields?.count, "field")), \(count(spec.consents?.count, "consent"))")
                .font(DS.Typography.callout)
                .foregroundColor(DS.Palette.muted)
            if let warning = spec.warning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(DS.Typography.callout)
                    .foregroundColor(DS.Palette.warning)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func count(_ value: Int?, _ noun: String) -> String {
        let value = value ?? 0
        return value == 1 ? "1 \(noun)" : "\(value) \(noun)s"
    }
}

private struct TextAction: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.headline)
                .foregroundColor(DS.Palette.accent)
                .frame(minWidth: DS.Size.tapTarget, minHeight: DS.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
