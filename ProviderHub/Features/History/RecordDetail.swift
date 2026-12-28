import SwiftUI

/// One past check, with a way back to its provider.
struct RecordDetail: View {
    let id: UUID

    @EnvironmentObject private var store: ProviderStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Space.m) {
                if let record = store.records.first(where: { $0.id == id }) {
                    ResultCard(record: record)
                    if store.entry(record.providerID) != nil {
                        SecondaryButton(title: "Open \(record.providerName)", icon: "arrow.right.circle") {
                            router.historyPath.append(.provider(record.providerID))
                        }
                    } else {
                        Text("This provider is no longer in the app.")
                            .font(DS.Typography.callout)
                            .foregroundColor(DS.Palette.muted)
                    }
                } else {
                    EmptyState(
                        icon: "questionmark.circle",
                        title: "Check not found",
                        message: "It may have been deleted.",
                        actionTitle: "Go back"
                    ) { dismiss() }
                }
            }
            .padding(DS.Space.m)
        }
        .screenBackground()
        .navigationTitle("Check")
        .navigationBarTitleDisplayMode(.inline)
    }
}
