import SwiftUI

struct ProviderDetail: View {
    let id: String

    @EnvironmentObject private var state: ProviderStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var awaitingAnswer = false

    var body: some View {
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
            } else if !isRunning, let result = state.lastResult[id] {
                ResultCard(result: result)
            }

            if state.entry(id)?.isActive == true {
                Button {
                    state.moveToResting(id)
                    dismiss()
                } label: {
                    Label("Move back to Resting", systemImage: "moon.zzz")
                }
            } else if !isRunning, !awaitingAnswer, state.lastResult[id]?.passed == true {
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
            return "Sends this spec to the endpoint and reads the status in its reply."
        }
    }

    private func runCheck(_ spec: ProviderSpec) {
        switch spec.mode {
        case .manual:
            awaitingAnswer = true
            if let url = spec.referenceURL { openURL(url) }
        case .automated:
            Task { await state.runCheck(id) }
        }
    }

    private func answer(_ worked: Bool) {
        state.recordManualCheck(id, passed: worked)
        awaitingAnswer = false
    }
}

struct ResultCard: View {
    let result: CheckRecord

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.title2)
                .foregroundColor(result.passed ? .green : .red)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(result.passed ? "Passed" : "Failed").font(.headline)
                Text(result.message).font(.subheadline)
                Text(result.date.formatted(date: .abbreviated, time: .shortened))
                    .font(DS.Typography.caption)
                    .foregroundColor(DS.Palette.muted)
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
