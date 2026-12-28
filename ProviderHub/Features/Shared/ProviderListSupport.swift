import SwiftUI

/// The sort menu shown above the Resting and Active lists.
struct SortMenu: View {
    @Binding var sort: ProviderSort

    var body: some View {
        Menu {
            Picker("Sort by", selection: $sort) {
                ForEach(ProviderSort.allCases) { Text($0.rawValue).tag($0) }
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
        .accessibilityValue(sort.rawValue)
    }
}

extension View {
    /// Asks before deleting the provider held in `entry`.
    func confirmsDelete(of entry: Binding<ProviderEntry?>, onDelete: @escaping (ProviderEntry) -> Void) -> some View {
        confirmationDialog(
            "Delete \(entry.wrappedValue?.spec.name ?? "provider")?",
            isPresented: Binding(
                get: { entry.wrappedValue != nil },
                set: { if !$0 { entry.wrappedValue = nil } }
            ),
            titleVisibility: .visible,
            presenting: entry.wrappedValue
        ) { provider in
            Button("Delete", role: .destructive) { onDelete(provider) }
        } message: { _ in
            Text("Its past checks stay in History.")
        }
    }

    /// The look shared by every list in the app.
    func listScreen() -> some View {
        listStyle(.insetGrouped).screenBackground()
    }
}

/// Shown when a search or filter hides everything.
struct NoMatches: View {
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        EmptyState(
            icon: "magnifyingglass",
            title: "No matches",
            message: message,
            actionTitle: actionTitle,
            action: action
        )
    }
}
