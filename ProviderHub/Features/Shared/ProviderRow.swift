import SwiftUI

struct ProviderRow: View {
    let entry: ProviderEntry
    let state: CheckState
    let result: CheckRecord?
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.s) {
                StatusIndicator(state: state)
                VStack(alignment: .leading, spacing: DS.Space.xxs) {
                    Text(verbatim: entry.spec.name)
                        .font(DS.Typography.headline)
                        .foregroundColor(DS.Palette.text)
                    Text(verbatim: entry.id)
                        .font(DS.Typography.mono)
                        .foregroundColor(DS.Palette.muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(status)
                        .font(DS.Typography.caption)
                        .foregroundColor(state.tint)
                        .lineLimit(2)
                    if typeSize.isAccessibilitySize { ModeBadge(mode: entry.spec.mode) }
                }
                Spacer(minLength: DS.Space.xs)
                if !typeSize.isAccessibilitySize { ModeBadge(mode: entry.spec.mode) }
                Image(systemName: "chevron.right")
                    .font(DS.Typography.captionStrong)
                    .foregroundColor(DS.Palette.muted)
            }
            .frame(minHeight: DS.Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.spec.name)
        .accessibilityValue("\(entry.spec.mode.label). \(status)")
        .accessibilityHint("Opens the provider")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
        .listRowBackground(DS.Palette.surface)
        .listRowSeparatorTint(DS.Palette.separator)
    }

    /// Says in words what the dot says in color.
    private var status: String {
        switch state {
        case .running:
            return "Checking…"
        case .unchecked:
            return "Not checked"
        case .passed, .failed:
            guard let result else { return state.label }
            let time = "\(state.label) \(result.date.formatted(.relative(presentation: .named)))"
            return state == .failed ? "\(time): \(result.message)" : time
        }
    }
}

/// The status dot, or a spinner of the same width while a check runs.
struct StatusIndicator: View {
    let state: CheckState

    var body: some View {
        ZStack {
            if state == .running {
                ProgressView().controlSize(.small)
            } else {
                StatusDot(state: state)
            }
        }
        .frame(width: DS.Space.l)
    }
}

struct ModeBadge: View {
    let mode: ProviderMode

    var body: some View {
        Badge(text: mode.label, tint: mode == .manual ? DS.Palette.muted : DS.Palette.accent)
    }
}
