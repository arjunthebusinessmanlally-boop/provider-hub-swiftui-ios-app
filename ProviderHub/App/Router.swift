import SwiftUI

enum AppTab: Hashable {
    case resting, active, add, history
}

enum Route: Hashable {
    case provider(String)
    case record(UUID)
    case settings
}

/// Which tab is showing and what is pushed in each, so any screen or toast can link anywhere.
@MainActor
final class Router: ObservableObject {
    @Published var tab = AppTab.resting
    @Published var restingPath: [Route] = []
    @Published var activePath: [Route] = []
    @Published var historyPath: [Route] = []

    func showProvider(_ id: String, isActive: Bool) {
        if isActive {
            activePath = [.provider(id)]
            tab = .active
        } else {
            restingPath = [.provider(id)]
            tab = .resting
        }
    }

    func showResting() {
        restingPath = []
        tab = .resting
    }

    func showSettings() {
        restingPath = [.settings]
        tab = .resting
    }
}

extension View {
    /// The destinations shared by every tab's navigation stack.
    func routeDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .provider(let id): ProviderDetail(id: id)
            case .record(let id): RecordDetail(id: id)
            case .settings: SettingsScreen()
            }
        }
    }

    /// The app background behind a list, form or scroll view.
    func screenBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(DS.Palette.background.ignoresSafeArea())
    }
}

/// Hands the saved settings to the form once, so typing is never overwritten.
private struct SettingsScreen: View {
    @EnvironmentObject private var store: ProviderStore

    var body: some View {
        SettingsView(saved: store.settings).id(store.isLoaded)
    }
}
