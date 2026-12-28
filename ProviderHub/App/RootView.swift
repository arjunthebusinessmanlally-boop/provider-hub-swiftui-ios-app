import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router

    var body: some View {
        TabView(selection: $router.tab) {
            RestingView()
                .materialTabBar()
                .tabItem { Label("Resting", systemImage: "tray.and.arrow.down") }
                .badge(store.resting.count)
                .tag(AppTab.resting)
            ActiveView()
                .materialTabBar()
                .tabItem { Label("Active", systemImage: "checkmark.seal.fill") }
                .badge(store.active.count)
                .tag(AppTab.active)
            AddView()
                .materialTabBar()
                .tabItem { Label("Add", systemImage: "plus.circle.fill") }
                .tag(AppTab.add)
            HistoryView()
                .materialTabBar()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(AppTab.history)
        }
        .toast($store.toast)
    }
}

private extension View {
    func materialTabBar() -> some View {
        toolbarBackground(.ultraThinMaterial, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }
}
