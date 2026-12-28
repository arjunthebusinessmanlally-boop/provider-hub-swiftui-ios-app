import SwiftUI

struct HistoryView: View {
    private enum Filter: String, CaseIterable, Identifiable {
        case all = "All"
        case pass = "Pass"
        case fail = "Fail"
        var id: String { rawValue }

        func includes(_ record: CheckRecord) -> Bool {
            switch self {
            case .all: return true
            case .pass: return record.passed
            case .fail: return !record.passed
            }
        }
    }

    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @State private var query = ""
    @State private var filter = Filter.all
    @State private var isConfirmingClear = false

    var body: some View {
        NavigationStack(path: $router.historyPath) {
            List {
                if !store.records.isEmpty {
                    Section {
                        ForEach(visible, content: row)
                    } header: {
                        filterChips
                    }
                }
            }
            .listScreen()
            .animation(DS.Motion.snappy, value: visible.map(\.id))
            .overlay { emptyState }
            .searchable(text: $query, prompt: "Provider or message")
            .navigationTitle("History")
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    ShareLink(
                        item: ExportFile(name: "provider-hub-history.json", content: visible),
                        preview: SharePreview("Check history")
                    ) {
                        Label("Export history", systemImage: "square.and.arrow.up")
                    }
                    .disabled(visible.isEmpty)
                    Button("Clear all") { isConfirmingClear = true }
                        .disabled(store.records.isEmpty)
                }
            }
            .confirmationDialog("Clear all history?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
                Button("Clear all", role: .destructive, action: store.clearRecords)
            } message: {
                Text("Every provider goes back to \"Not checked\". Active ones stay active.")
            }
            .routeDestinations()
        }
    }

    private var visible: [CheckRecord] {
        let text = query.trimmed
        return store.records.filter { record in
            filter.includes(record) && (
                text.isEmpty
                    || record.providerName.localizedCaseInsensitiveContains(text)
                    || record.providerID.localizedCaseInsensitiveContains(text)
                    || record.message.localizedCaseInsensitiveContains(text)
            )
        }
    }

    private var filterChips: some View {
        HStack(spacing: DS.Space.xs) {
            ForEach(Filter.allCases) { option in
                FilterChip(title: option.rawValue, isSelected: option == filter) { filter = option }
            }
        }
        .textCase(nil)
        .padding(.bottom, DS.Space.xs)
    }

    private func row(_ record: CheckRecord) -> some View {
        RecordRow(record: record) { router.historyPath.append(.record(record.id)) }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) { store.deleteRecord(record.id) } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.isLoaded, store.records.isEmpty {
            EmptyState(
                icon: "clock.arrow.circlepath",
                title: "No checks yet",
                message: "Every check you run is listed here.",
                actionTitle: "Go to Resting"
            ) { router.showResting() }
        } else if store.isLoaded, visible.isEmpty {
            NoMatches(message: "No check matches this search and filter.", actionTitle: "Show all") {
                query = ""
                filter = .all
            }
        }
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.captionStrong)
                .foregroundColor(isSelected ? DS.Palette.onAccent : DS.Palette.text)
                .padding(.horizontal, DS.Space.m)
                .padding(.vertical, DS.Space.xs)
                .background(isSelected ? DS.Palette.accentFill : DS.Palette.surfaceElevated, in: Capsule())
                .frame(minWidth: DS.Size.tapTarget, minHeight: DS.Size.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Show \(title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct RecordRow: View {
    let record: CheckRecord
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.s) {
                Image(systemName: state.icon)
                    .font(.title3)
                    .foregroundColor(state.tint)
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(verbatim: record.providerName)
                        .font(DS.Typography.headline)
                        .foregroundColor(DS.Palette.text)
                    Text(verbatim: record.message)
                        .font(DS.Typography.callout)
                        .foregroundColor(DS.Palette.muted)
                        .lineLimit(2)
                    Text(date)
                        .font(DS.Typography.caption)
                        .foregroundColor(DS.Palette.muted)
                }
                Spacer(minLength: DS.Space.xs)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.captionStrong)
                    .foregroundColor(DS.Palette.muted)
            }
            .frame(minHeight: DS.Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(record.providerName), \(state.label)")
        .accessibilityValue("\(record.message). \(date)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
        .listRowBackground(DS.Palette.surface)
        .listRowSeparatorTint(DS.Palette.separator)
    }

    private var state: CheckState { CheckState(passed: record.passed) }
    private var date: String { record.date.formatted(date: .abbreviated, time: .shortened) }
}
