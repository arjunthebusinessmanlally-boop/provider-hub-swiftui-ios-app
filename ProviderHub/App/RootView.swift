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
        .onChange(of: router.tab) { _ in Haptics.tabChanged() }
        .onChange(of: store.runningChecks.count) { [old = store.runningChecks.count] count in
            // A bulk run gives one haptic at the start, not one per provider.
            if count > old, store.bulkProgress == nil || store.bulkProgress?.done == 0 { Haptics.checkStarted() }
        }
        .onChange(of: store.feedback) { feedback in
            if let feedback { Haptics.checkFinished(passed: feedback.passed) }
        }
    }
}

private extension View {
    func materialTabBar() -> some View {
        toolbarBackground(.ultraThinMaterial, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }
}
