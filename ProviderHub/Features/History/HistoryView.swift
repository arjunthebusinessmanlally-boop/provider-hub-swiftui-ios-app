import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.historyPath) {
            List(store.records) { record in
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(verbatim: record.providerName).font(DS.Typography.headline)
                    Text(verbatim: record.message).font(DS.Typography.caption)
                }
            }
            .listScreen()
            .overlay {
                if store.isLoaded, store.records.isEmpty {
                    EmptyState(
                        icon: "clock.arrow.circlepath",
                        title: "No checks yet",
                        message: "Every check you run is listed here.",
                        actionTitle: "Go to Resting"
                    ) { router.showResting() }
                }
            }
            .navigationTitle("History")
            .routeDestinations()
        }
    }
}
