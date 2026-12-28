import SwiftUI

// MARK: - App

@main
struct ProviderHubApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(state)
        }
    }
}

enum AppTab: Hashable {
    case resting, active, add, settings
}

struct RootView: View {
    @EnvironmentObject private var state: AppState
    @State private var tab = AppTab.resting

    var body: some View {
        TabView(selection: $tab) {
            RestingView(tab: $tab)
                .tabItem { Label("Resting", systemImage: "moon.zzz") }
                .badge(state.resting.count)
                .tag(AppTab.resting)
            ActiveView(tab: $tab)
                .tabItem { Label("Active", systemImage: "bolt") }
                .badge(state.active.count)
                .tag(AppTab.active)
            AddProviderView(tab: $tab)
                .tabItem { Label("Add", systemImage: "plus.circle") }
                .tag(AppTab.add)
            SettingsView(saved: state.settings)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { state.errorMessage != nil },
                set: { if !$0 { state.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(state.errorMessage ?? "")
        }
    }
}

// MARK: - Resting

struct RestingView: View {
    @EnvironmentObject private var state: AppState
    @Binding var tab: AppTab
    @State private var selected: ProviderSpec?

    var body: some View {
        NavigationStack {
            List(state.resting) { spec in
                Button { selected = spec } label: {
                    ProviderRow(spec: spec, result: state.results[spec.id])
                }
                .swipeActions {
                    if state.isUserAdded(spec.id) {
                        Button("Delete", role: .destructive) { state.delete(spec.id) }
                    }
                }
            }
            .overlay {
                if state.resting.isEmpty {
                    EmptyState(
                        icon: "moon.zzz",
                        title: "Nothing resting",
                        message: "New providers wait here until a check passes.",
                        actionTitle: "Add a provider"
                    ) { tab = .add }
                }
            }
            .navigationTitle("Resting")
        }
        .sheet(item: $selected) { ProviderDetail(id: $0.id) }
    }
}

// MARK: - Active

struct ActiveView: View {
    @EnvironmentObject private var state: AppState
    @Binding var tab: AppTab
    @State private var selected: ProviderSpec?

    var body: some View {
        NavigationStack {
            List(state.active) { spec in
                Button { selected = spec } label: {
                    ProviderRow(spec: spec, result: state.results[spec.id], showsResult: true)
                }
                .swipeActions {
                    Button { state.moveToResting(spec.id) } label: {
                        Label("Rest", systemImage: "moon.zzz")
                    }
                    .tint(.indigo)
                }
                .contextMenu {
                    Button { state.moveToResting(spec.id) } label: {
                        Label("Move back to Resting", systemImage: "moon.zzz")
                    }
                }
            }
            .overlay {
                if state.active.isEmpty {
                    EmptyState(
                        icon: "bolt",
                        title: "Nothing active",
                        message: "Open a resting provider, run its check, then move it here.",
                        actionTitle: "Go to Resting"
                    ) { tab = .resting }
                }
            }
            .navigationTitle("Active")
            .toolbar {
                NavigationLink { AccountsView() } label: {
                    Label("Check results", systemImage: "clock.arrow.circlepath")
                }
            }
        }
        .sheet(item: $selected) { ProviderDetail(id: $0.id) }
    }
}

// MARK: - Row

struct ProviderRow: View {
    let spec: ProviderSpec
    let result: CheckResult?
    var showsResult = false

    var body: some View {
        HStack(spacing: 12) {
            StatusDot(passed: result?.passed)
            VStack(alignment: .leading, spacing: 3) {
                Text(spec.name)
                    .font(.body.weight(.medium))
                    .foregroundColor(.primary)
                Text(spec.id)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if showsResult, let result {
                    Text(result.message)
                        .font(.caption)
                        .foregroundColor(result.passed ? .secondary : .red)
                        .lineLimit(2)
                    CheckDate(date: result.lastChecked)
                }
            }
            Spacer(minLength: 8)
            ModeBadge(mode: spec.mode)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct StatusDot: View {
    /// nil means the provider has never been checked.
    let passed: Bool?

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 10, height: 10)
            .accessibilityElement()
            .accessibilityLabel(label)
    }

    private var color: Color {
        switch passed {
        case .some(true): return .green
        case .some(false): return .red
        case .none: return Color(.systemGray3)
        }
    }

    private var label: String {
        switch passed {
        case .some(true): return "Last check passed"
        case .some(false): return "Last check failed"
        case .none: return "Not checked"
        }
    }
}

struct ModeBadge: View {
    let mode: ProviderMode

    var body: some View {
        Text(mode.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundColor(color)
            .fixedSize()
    }

    private var color: Color { mode == .manual ? .orange : .blue }
}

struct CheckDate: View {
    let date: Date

    var body: some View {
        Text("Checked \(date.formatted(date: .abbreviated, time: .shortened))")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.secondary)
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 6)
            }
        }
        .padding(32)
    }
}

// MARK: - Detail

struct ProviderDetail: View {
    let id: String

    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var awaitingAnswer = false

    var body: some View {
        NavigationStack {
            Group {
                if let spec = state.provider(id) {
                    List {
                        checkSection(spec)
                        SpecSummary(spec: spec)
                    }
                } else {
                    EmptyState(icon: "questionmark.circle", title: "Provider removed", message: "It is no longer in the app.")
                }
            }
            .navigationTitle(state.provider(id)?.name ?? "Provider")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var isRunning: Bool { state.runningChecks.contains(id) }

    @ViewBuilder
    private func checkSection(_ spec: ProviderSpec) -> some View {
        Section {
            Button { runCheck(spec) } label: {
                HStack {
                    Label("Run check", systemImage: spec.mode == .manual ? "safari" : "play.circle")
                    Spacer()
                    if isRunning { ProgressView() }
                }
            }
            .disabled(isRunning)

            if awaitingAnswer {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Did it work?").font(.headline)
                    HStack {
                        // Explicit styles keep the two buttons separately tappable in a List row.
                        Button { answer(true) } label: {
                            Label("Yes", systemImage: "checkmark").frame(maxWidth: .infinity)
                        }
                        .tint(.green)
                        Button { answer(false) } label: {
                            Label("No", systemImage: "xmark").frame(maxWidth: .infinity)
                        }
                        .tint(.red)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.vertical, 4)
            } else if !isRunning, let result = state.results[id] {
                ResultCard(result: result)
            }

            if state.isActive(id) {
                Button {
                    state.moveToResting(id)
                    dismiss()
                } label: {
                    Label("Move back to Resting", systemImage: "moon.zzz")
                }
            } else if !isRunning, !awaitingAnswer, state.results[id]?.passed == true {
                Button {
                    state.moveToActive(id)
                    dismiss()
                } label: {
                    Label("Move to Active", systemImage: "bolt.fill")
                        .font(.body.weight(.semibold))
                }
            }
        } header: {
            Text("Check")
        } footer: {
            Text(checkHint(spec))
        }
    }

    private func checkHint(_ spec: ProviderSpec) -> String {
        switch spec.mode {
        case .manual where spec.referenceURL == nil:
            return "No reference URL. Check this provider yourself, then record the result."
        case .manual:
            return "Opens the reference URL in your browser. Come back here to record the result."
        case .automated:
            return "Sends one GET request to the endpoint. Nothing is submitted."
        }
    }

    private func runCheck(_ spec: ProviderSpec) {
        switch spec.mode {
        case .manual:
            awaitingAnswer = true
            if let url = spec.referenceURL { openURL(url) }
        case .automated:
            Task { await state.runAutomatedCheck(id) }
        }
    }

    private func answer(_ worked: Bool) {
        state.recordManualCheck(id, worked: worked)
        awaitingAnswer = false
    }
}

struct ResultCard: View {
    let result: CheckResult

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.title2)
                .foregroundColor(result.passed ? .green : .red)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(result.passed ? "Passed" : "Failed").font(.headline)
                Text(result.message).font(.subheadline)
                CheckDate(date: result.lastChecked)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Every field present in a spec. Shared by the detail sheet and the intake preview.
struct SpecSummary: View {
    let spec: ProviderSpec

    var body: some View {
        Section("Spec") {
            SpecValue("Name", spec.name)
            SpecValue("ID", spec.id, monospaced: true)
            HStack {
                Text("Mode").foregroundColor(.secondary)
                Spacer()
                ModeBadge(mode: spec.mode)
            }
            SpecValue("URL", spec.url, monospaced: true)
            SpecValue("Endpoint", spec.endpoint, monospaced: true)
            SpecValue("Submit", spec.submit, monospaced: true)
            SpecValue("Success text", spec.successText?.joined(separator: "\n"))
            SpecValue("Reward hint", spec.rewardHint)
            SpecValue("Notes", spec.notes)
        }
        if let fields = spec.fields, !fields.isEmpty {
            Section("Fields") {
                ForEach(Array(fields.enumerated()), id: \.offset) { _, field in
                    SpecItem(title: field.key, tag: field.type, selector: field.selector)
                }
            }
        }
        if let consents = spec.consents, !consents.isEmpty {
            Section("Consents") {
                ForEach(Array(consents.enumerated()), id: \.offset) { _, consent in
                    SpecItem(
                        title: consent.label ?? consent.key,
                        tag: consent.required == true ? "required" : "optional",
                        selector: consent.selector
                    )
                }
            }
        }
    }
}

/// A label above its value. Draws nothing when the value is missing.
struct SpecValue: View {
    let label: String
    let value: String?
    let monospaced: Bool

    init(_ label: String, _ value: String?, monospaced: Bool = false) {
        self.label = label
        self.value = value
        self.monospaced = monospaced
    }

    var body: some View {
        if let value, !value.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.caption).foregroundColor(.secondary)
                // verbatim: pasted text must not be interpreted as Markdown.
                Text(verbatim: value)
                    .font(monospaced ? .callout.monospaced() : .callout)
                    .textSelection(.enabled)
            }
        }
    }
}

struct SpecItem: View {
    let title: String
    let tag: String
    let selector: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(verbatim: title)
                Spacer()
                Text(verbatim: tag).font(.caption).foregroundColor(.secondary)
            }
            if let selector {
                Text(verbatim: selector)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Add

struct AddProviderView: View {
    @EnvironmentObject private var state: AppState
    @Binding var tab: AppTab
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
      "endpoint": "https://example.com",
      "success_text": ["Example Domain"]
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
                    SpecSummary(spec: spec)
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
                    Button("View") { tab = .resting }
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

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @State private var draft: AppSettings
    @State private var errorMessage: String?
    @FocusState private var isEditing: Bool

    init(saved: AppSettings) {
        _draft = State(initialValue: saved)
    }

    var body: some View {
        NavigationStack {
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
                Section {
                    NavigationLink { AccountsView() } label: {
                        Label("Check results", systemImage: "clock.arrow.circlepath")
                    }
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

// MARK: - Check results

struct AccountsView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        List(state.history) { result in
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: result.providerName).font(.headline)
                ResultCard(result: result)
            }
        }
        .overlay {
            if state.history.isEmpty {
                EmptyState(
                    icon: "clock.arrow.circlepath",
                    title: "No checks yet",
                    message: "The last result for each provider appears here."
                )
            }
        }
        .navigationTitle("Check results")
        .navigationBarTitleDisplayMode(.inline)
    }
}
