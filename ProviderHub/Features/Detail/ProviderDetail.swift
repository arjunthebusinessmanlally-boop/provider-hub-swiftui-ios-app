import SwiftUI

struct ProviderDetail: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    /// Changes if the user edits the id.
    @State private var id: String
    @State private var page: ReferencePage?
    @State private var isAwaitingAnswer = false
    @State private var isEditing = false
    @State private var pendingDelete: ProviderEntry?

    init(id: String) {
        _id = State(initialValue: id)
    }

    var body: some View {
        Group {
            if let entry = store.entry(id) {
                content(entry)
            } else if store.isLoaded {
                EmptyState(
                    icon: "questionmark.circle",
                    title: "Provider not found",
                    message: "It may have been deleted.",
                    actionTitle: "Go back"
                ) { dismiss() }
                .frame(maxHeight: .infinity)
                .screenBackground()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ entry: ProviderEntry) -> some View {
        ScrollView {
            VStack(spacing: DS.Space.m) {
                HeaderCard(spec: entry.spec)
                actionCard(entry.spec)
                if isAwaitingAnswer {
                    AnswerCard { passed in
                        isAwaitingAnswer = false
                        store.recordManualCheck(id, passed: passed)
                    }
                } else if let record = store.lastResult[id], !isRunning {
                    ResultCard(record: record)
                        .id(record.id)
                        .transition(.opacity)
                }
                moveCard(entry)
                SpecCard(spec: entry.spec)
            }
            .padding(DS.Space.m)
            .animation(DS.Motion.snappy, value: store.state(of: id))
            .animation(DS.Motion.snappy, value: isAwaitingAnswer)
        }
        .refreshable { await store.load() }
        .screenBackground()
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button { isEditing = true } label: { Label("Edit JSON", systemImage: "square.and.pencil") }
                Menu {
                    Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Button(role: .destructive) { pendingDelete = entry } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .confirmsDelete(of: $pendingDelete) { provider in
            store.remove(provider.id)
            dismiss()
        }
        .sheet(item: $page) { SafariView(url: $0.url).ignoresSafeArea() }
        .sheet(isPresented: $isEditing) {
            SpecEditor(original: entry.spec) { id = $0.id }
        }
    }

    // MARK: Check

    private var isRunning: Bool { store.runningChecks.contains(id) }

    private func actionCard(_ spec: ProviderSpec) -> some View {
        Card {
            SectionHeader(title: "Check", subtitle: hint(spec))
            switch spec.mode {
            case .automated:
                PrimaryButton(title: isRunning ? "Checking" : "Run check", icon: "play.fill", isLoading: isRunning) {
                    store.startCheck(id)
                }
                if isRunning {
                    HStack {
                        Text("Waiting for a reply. This can take up to 2 minutes.")
                            .font(DS.Typography.caption)
                            .foregroundColor(DS.Palette.muted)
                        Spacer(minLength: DS.Space.xs)
                        if store.canCancelCheck(id) {
                            Button("Cancel") { store.cancelCheck(id) }
                                .frame(minWidth: DS.Size.tapTarget, minHeight: DS.Size.tapTarget)
                                .accessibilityLabel("Cancel check")
                        }
                    }
                } else if needsBaseURL(spec) {
                    SecondaryButton(title: "Set base URL in Settings", icon: "gearshape") { router.showSettings() }
                } else if spec.endpoint == nil {
                    SecondaryButton(title: "Add an endpoint", icon: "square.and.pencil") { isEditing = true }
                }
            case .manual:
                PrimaryButton(
                    title: spec.referenceURL == nil ? "Record a result" : "Open",
                    icon: spec.referenceURL == nil ? "checklist" : "safari"
                ) {
                    isAwaitingAnswer = true
                    page = spec.referenceURL.map(ReferencePage.init)
                }
            }
        }
    }

    private func hint(_ spec: ProviderSpec) -> String {
        switch spec.mode {
        case .automated:
            return "Sends this spec to the endpoint and reads the status in its reply."
        case .manual where spec.referenceURL == nil:
            return "This provider has no page to open. Check it yourself, then record the result."
        case .manual:
            return "Opens the reference page. Close it to record what you saw."
        }
    }

    private func needsBaseURL(_ spec: ProviderSpec) -> Bool {
        spec.endpoint?.hasPrefix("/") == true && store.settings.endpointBaseURL.isEmpty
    }

    // MARK: Move

    @ViewBuilder
    private func moveCard(_ entry: ProviderEntry) -> some View {
        if entry.isActive {
            Card {
                SectionHeader(title: "Active")
                SecondaryButton(title: "Move back to Resting", icon: "tray.and.arrow.down") {
                    store.moveToResting(id)
                }
            }
        } else if !isRunning, !isAwaitingAnswer {
            Card {
                SectionHeader(title: "Resting")
                switch store.state(of: id) {
                case .passed:
                    PrimaryButton(title: "Move to Active", icon: "checkmark.seal.fill") { store.moveToActive(id) }
                case .failed:
                    Text("Fix and re-check to move.")
                        .font(DS.Typography.callout)
                        .foregroundColor(DS.Palette.muted)
                case .unchecked, .running:
                    Text("Once a check passes, you can move this to Active.")
                        .font(DS.Typography.callout)
                        .foregroundColor(DS.Palette.muted)
                }
            }
        }
    }

    private func duplicate() {
        guard let copy = store.duplicate(id) else { return }
        store.toast = ToastItem("Duplicated as \(copy)", style: .success, actionTitle: "Open") {
            router.showProvider(copy, isActive: false)
        }
    }
}

private struct ReferencePage: Identifiable {
    let url: URL
    var id: URL { url }
}

// MARK: - Cards

private struct HeaderCard: View {
    let spec: ProviderSpec

    var body: some View {
        Card {
            Text(verbatim: spec.name)
                .font(DS.Typography.title)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: spec.id)
                .font(DS.Typography.mono)
                .foregroundColor(DS.Palette.muted)
                .textSelection(.enabled)
            ModeBadge(mode: spec.mode)
            if let hint = spec.rewardHint, !hint.isBlank {
                Label(hint, systemImage: "gift")
                    .font(DS.Typography.callout)
                    .foregroundColor(DS.Palette.warning)
            }
        }
    }
}

/// Asks what happened after a manual check.
private struct AnswerCard: View {
    let onAnswer: (Bool) -> Void

    var body: some View {
        Card {
            SectionHeader(title: "Result", subtitle: "Did it work as expected?")
            PrimaryButton(title: "Mark passed", icon: "checkmark") { onAnswer(true) }
            DestructiveButton(title: "Mark failed", icon: "xmark") { onAnswer(false) }
        }
    }
}

struct SpecCard: View {
    let spec: ProviderSpec

    var body: some View {
        Card {
            SectionHeader(title: "Spec")
            SpecValue(label: "URL", value: spec.url, isMono: true)
            SpecValue(label: "Endpoint", value: spec.endpoint, isMono: true)
            SpecValue(label: "Fields", value: "\(spec.fields?.count ?? 0)")
            SpecValue(label: "Consents", value: "\(spec.consents?.count ?? 0)")
            SpecValue(label: "Submit", value: spec.submit, isMono: true)
            SpecValue(label: "Success text", value: spec.successText?.joined(separator: ", "))
            SpecValue(label: "Notes", value: spec.notes)
        }
    }
}

/// A label above its value. Draws nothing when the value is missing.
struct SpecValue: View {
    let label: String
    let value: String?
    var isMono = false

    var body: some View {
        if let value, !value.isBlank {
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(label)
                    .font(DS.Typography.caption)
                    .foregroundColor(DS.Palette.muted)
                Text(verbatim: value)
                    .font(isMono ? DS.Typography.monoBody : DS.Typography.body)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
