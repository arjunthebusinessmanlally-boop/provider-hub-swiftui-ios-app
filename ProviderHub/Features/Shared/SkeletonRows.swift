import SwiftUI

/// Placeholder rows for a slow load. They stay hidden for the first 150 ms, so a
/// normal launch never flashes them.
struct SkeletonRows: View {
    private static let count = 4
    private static let delay: UInt64 = 150_000_000
    private static let dimmed = 0.4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    @State private var isDimmed = false

    var body: some View {
        ForEach(0..<Self.count, id: \.self) { _ in
            HStack(spacing: DS.Space.s) {
                Circle().frame(width: DS.Size.dot, height: DS.Size.dot).frame(width: DS.Space.l)
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text("Provider name").font(DS.Typography.headline)
                    Text("provider-id").font(DS.Typography.mono)
                }
                Spacer()
            }
            .foregroundColor(DS.Palette.muted)
            .redacted(reason: .placeholder)
            .frame(minHeight: DS.Size.row)
            .opacity(isVisible ? (isDimmed ? Self.dimmed : 1) : 0)
            .listRowBackground(DS.Palette.surface.opacity(isVisible ? 1 : 0))
            .listRowSeparator(.hidden)
        }
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(nanoseconds: Self.delay)
            guard !Task.isCancelled else { return }
            withAnimation(DS.Motion.fade) { isVisible = true }
            guard !reduceMotion else { return }
            withAnimation(DS.Motion.pulse) { isDimmed = true }
        }
    }
}
