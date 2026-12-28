import SwiftUI

struct RestingView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.restingPath) {
            List(store.resting) { entry in
                NavigationLink(value: Route.provider(entry.id)) {
                    ProviderRow(spec: entry.spec, result: store.lastResult[entry.id])
                }
            }
            .screenBackground()
            .overlay {
                if store.isLoaded, store.resting.isEmpty {
                    EmptyState(
                        icon: "tray.and.arrow.down",
                        title: "Nothing resting",
                        message: "New providers wait here until a check passes.",
                        actionTitle: "Add a provider"
                    ) { router.tab = .add }
                }
            }
            .navigationTitle("Resting")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(value: Route.settings) { Label("Settings", systemImage: "gearshape") }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { router.tab = .add } label: { Label("Add", systemImage: "plus") }
                }
            }
            .routeDestinations()
        }
    }
}
