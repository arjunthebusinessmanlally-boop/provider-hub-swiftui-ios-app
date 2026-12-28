import SwiftUI

@main
struct ProviderHubApp: App {
    @StateObject private var store = ProviderStore()
    @StateObject private var router = Router()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Self.useRoundedTitles()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(router)
                .tint(DS.Palette.accent)
                .task { await store.load() }
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { store.flush() }
        }
    }

    /// SwiftUI has no rounded navigation titles on iOS 16. Only the fonts are set,
    /// so the bar keeps its standard backgrounds and collapsing behavior.
    private static func useRoundedTitles() {
        func rounded(_ style: UIFont.TextStyle) -> UIFont {
            let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style)
                .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.bold]])
            return UIFont(descriptor: base.withDesign(.rounded) ?? base, size: 0)
        }
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: rounded(.largeTitle)]
        UINavigationBar.appearance().titleTextAttributes = [.font: rounded(.headline)]
    }
}
