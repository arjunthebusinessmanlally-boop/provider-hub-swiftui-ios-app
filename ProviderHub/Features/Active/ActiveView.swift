import SwiftUI

struct ActiveView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.activePath) {
            List(store.active) { entry in
                NavigationLink(value: Route.provider(entry.id)) {
                    ProviderRow(spec: entry.spec, result: store.lastResult[entry.id], showsResult: true)
                }
            }
            .screenBackground()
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
