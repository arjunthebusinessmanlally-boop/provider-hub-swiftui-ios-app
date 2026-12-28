import SwiftUI

struct RestingView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @AppStorage("restingSort") private var sort = ProviderSort.name
    @State private var query = ""
    @State private var pendingDelete: ProviderEntry?

    var body: some View {
        NavigationStack(path: $router.restingPath) {
            List {
                if !store.isLoaded { SkeletonRows() }
                if !visible.isEmpty {
                    Section {
                        ForEach(visible, content: row)
                    } header: {
                        SectionHeader(title: countText, subtitle: "Run a check to move one to Active.")
                            .padding(.bottom, DS.Space.xs)
                    }
                }
            }
            .listScreen()
            .animation(DS.Motion.snappy, value: visible.map(\.id))
            .overlay { emptyState }
            .searchable(text: $query, prompt: "Name or ID")
            .navigationTitle("Resting")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(value: Route.settings) { Label("Settings", systemImage: "gearshape") }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    SortMenu(sort: $sort)
                    Button { router.tab = .add } label: { Label("Add provider", systemImage: "plus") }
                }
            }
            .confirmsDelete(of: $pendingDelete) { store.remove($0.id) }
            .routeDestinations()
        }
    }

    private var visible: [ProviderEntry] {
        sort.sorted(store.resting.matching(query), results: store.lastResult)
    }

    private var countText: String {
        let count = visible.count
        return count == 1 ? "1 provider" : "\(count) providers"
    }

    private func row(_ entry: ProviderEntry) -> some View {
        ProviderRow(entry: entry, state: store.state(of: entry.id), result: store.lastResult[entry.id]) {
            router.restingPath.append(.provider(entry.id))
        }
        .swipeActions(edge: .leading) {
            if store.state(of: entry.id) == .passed {
                Button { store.moveToActive(entry.id) } label: {
                    Label("Move to Active", systemImage: "checkmark.seal")
                }
                .tint(.green)
            } else {
                // Moving needs a passing check, so offer the step that gets there.
                Button { startCheck(entry) } label: {
                    Label("Check", systemImage: "play.circle")
                }
                .tint(DS.Palette.accentFill)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button { pendingDelete = entry } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)
        }
    }

    private func startCheck(_ entry: ProviderEntry) {
        switch entry.spec.mode {
        case .automated: store.startCheck(entry.id)
        case .manual: router.restingPath.append(.provider(entry.id))
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.isLoaded, visible.isEmpty {
            if query.isBlank {
                EmptyState(
                    icon: "tray.and.arrow.down",
                    title: "Nothing resting",
                    message: "New providers wait here until a check passes.",
                    actionTitle: "Add a provider"
                ) { router.tab = .add }
            } else {
                NoMatches(
                    message: "No resting provider matches \"\(query)\".",
                    actionTitle: "Clear search"
                ) { query = "" }
            }
        }
    }
}
