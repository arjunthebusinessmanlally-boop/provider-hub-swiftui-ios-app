import SwiftUI

struct ActiveView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @AppStorage("activeSort") private var sort = ProviderSort.name
    @State private var query = ""
    @State private var pendingDelete: ProviderEntry?

    var body: some View {
        NavigationStack(path: $router.activePath) {
            List {
                if let progress = store.bulkProgress {
                    Section {
                        BulkProgressRow(progress: progress, onCancel: store.cancelBulkCheck)
                    }
                }
                if !store.isLoaded { SkeletonRows() }
                if !visible.isEmpty {
                    Section {
                        ForEach(visible, content: row)
                    } header: {
                        SectionHeader(title: countText, subtitle: "Passed a check and in use.")
                            .padding(.bottom, DS.Space.xs)
                    }
                }
            }
            .listScreen()
            .animation(DS.Motion.snappy, value: visible.map(\.id))
            .animation(DS.Motion.snappy, value: store.bulkProgress == nil)
            .overlay { emptyState }
            .searchable(text: $query, prompt: "Name or ID")
            .navigationTitle("Active")
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    SortMenu(sort: $sort)
                    Button("Check all") { store.startBulkCheck(store.active.map(\.id)) }
                        .disabled(store.active.isEmpty || store.bulkProgress != nil)
                }
            }
            .confirmsDelete(of: $pendingDelete) { store.remove($0.id) }
            .routeDestinations()
        }
    }

    private var visible: [ProviderEntry] {
        sort.sorted(store.active.matching(query), results: store.lastResult)
    }

    private var countText: String {
        let count = visible.count
        return count == 1 ? "1 provider" : "\(count) providers"
    }

    private func row(_ entry: ProviderEntry) -> some View {
        ProviderRow(entry: entry, state: store.state(of: entry.id), result: store.lastResult[entry.id]) {
            router.activePath.append(.provider(entry.id))
        }
        .swipeActions(edge: .leading) {
            Button { store.moveToResting(entry.id) } label: {
                Label("Move to Resting", systemImage: "tray.and.arrow.down")
            }
            .tint(.orange)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button { pendingDelete = entry } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.isLoaded, visible.isEmpty {
            if query.isBlank {
                EmptyState(
                    icon: "checkmark.seal",
                    title: "Nothing active yet",
                    message: "Open a resting provider and run its check. Once it passes, you can move it here.",
                    actionTitle: "Go to Resting"
                ) { router.showResting() }
            } else {
                NoMatches(
                    message: "No active provider matches \"\(query)\".",
                    actionTitle: "Clear search"
                ) { query = "" }
            }
        }
    }
}

/// Progress of "Check all", with a way to stop it.
private struct BulkProgressRow: View {
    let progress: BulkProgress
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            HStack {
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text("Checking \(progress.done + 1) of \(progress.total)")
                        .font(DS.Typography.headline)
                    Text(verbatim: progress.currentName)
                        .font(DS.Typography.caption)
                        .foregroundColor(DS.Palette.muted)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: DS.Space.xs)
                Button("Cancel", action: onCancel)
                    .buttonStyle(.borderless)
                    .frame(minWidth: DS.Size.tapTarget, minHeight: DS.Size.tapTarget)
                    .accessibilityLabel("Cancel checking all")
            }
            ProgressView(value: progress.fraction)
                .animation(DS.Motion.fade, value: progress.fraction)
                .accessibilityLabel("Progress")
        }
        .padding(.vertical, DS.Space.xxs)
        .listRowBackground(DS.Palette.surface)
    }
}
