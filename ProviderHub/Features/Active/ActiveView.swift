import SwiftUI

struct ActiveView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.activePath) {
            List(store.active) { entry in
                ProviderRow(entry: entry, state: store.state(of: entry.id), result: store.lastResult[entry.id]) {
                    router.activePath.append(.provider(entry.id))
                }
            }
            .listScreen()
            .overlay {
                if store.isLoaded, store.active.isEmpty {
                    EmptyState(
                        icon: "checkmark.seal",
                        title: "Nothing active yet",
                        message: "Open a resting provider and run its check. Once it passes, you can move it here.",
                        actionTitle: "Go to Resting"
                    ) { router.showResting() }
                }
            }
            .navigationTitle("Active")
            .routeDestinations()
        }
    }
}
