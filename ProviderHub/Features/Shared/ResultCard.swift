import SwiftUI

/// The outcome of one check, with the raw response behind a disclosure.
struct ResultCard: View {
    let record: CheckRecord

    @State private var showsResponse = false

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: DS.Space.s) {
                Image(systemName: state.icon)
                    .font(.largeTitle)
                    .foregroundColor(state.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(state.label)
                        .font(DS.Typography.title)
                        .foregroundColor(state.tint)
                    Text(verbatim: record.message)
                        .font(DS.Typography.body)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail = record.rewardDetail {
                        Label(detail, systemImage: "gift")
                            .font(DS.Typography.callout)
                            .foregroundColor(DS.Palette.warning)
                    }
                    Text(record.date.formatted(date: .abbreviated, time: .shortened))
                        .font(DS.Typography.caption)
                        .foregroundColor(DS.Palette.muted)
                }
            }
            .accessibilityElement(children: .combine)
            if let response = record.response, !response.isEmpty {
                Divider()
                DisclosureGroup(isExpanded: $showsResponse) {
                    ScrollView(.horizontal) {
                        Text(verbatim: response)
                            .font(DS.Typography.mono)
                            .textSelection(.enabled)
                            .padding(.vertical, DS.Space.xs)
                    }
                } label: {
                    Text("View response")
                        .font(DS.Typography.callout)
                        .frame(minHeight: DS.Size.tapTarget)
                }
            }
        }
    }

    private var state: CheckState { CheckState(passed: record.passed) }
}
