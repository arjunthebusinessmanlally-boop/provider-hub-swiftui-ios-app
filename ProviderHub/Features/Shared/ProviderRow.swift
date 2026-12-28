import SwiftUI

struct ProviderRow: View {
    let spec: ProviderSpec
    let result: CheckRecord?
    var showsResult = false

    var body: some View {
        HStack(spacing: 12) {
            StatusDot(state: CheckState(passed: result?.passed))
            VStack(alignment: .leading, spacing: 3) {
                Text(spec.name)
                    .font(.body.weight(.medium))
                    .foregroundColor(.primary)
                Text(spec.id)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if showsResult, let result {
                    Text(result.message)
                        .font(.caption)
                        .foregroundColor(result.passed ? .secondary : .red)
                        .lineLimit(2)
                    CheckDate(date: result.date)
                }
            }
            Spacer(minLength: 8)
            ModeBadge(mode: spec.mode)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ModeBadge: View {
    let mode: ProviderMode

    var body: some View {
        Badge(text: mode.label, tint: mode == .manual ? DS.Palette.warning : DS.Palette.accent)
    }
}

struct CheckDate: View {
    let date: Date

    var body: some View {
        Text("Checked \(date.formatted(date: .abbreviated, time: .shortened))")
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
