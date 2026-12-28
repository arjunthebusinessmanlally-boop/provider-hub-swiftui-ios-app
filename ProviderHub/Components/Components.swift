import SwiftUI

// MARK: - Status

/// A colored dot. Always pair it with visible status text: color alone is not enough.
struct StatusDot: View {
    let state: CheckState

    var body: some View {
        Circle()
            .fill(state.tint)
            .frame(width: DS.Size.dot, height: DS.Size.dot)
            .accessibilityElement()
            .accessibilityLabel(state.label)
    }
}

struct Badge: View {
    let text: String
    let tint: Color
    var uppercase = false

    var body: some View {
        Text(verbatim: uppercase ? text.uppercased() : text)
            .font(DS.Typography.captionStrong)
            .foregroundColor(tint)
            .padding(.horizontal, DS.Space.xs)
            .padding(.vertical, DS.Space.xxs)
            .background(tint.opacity(DS.Opacity.tint), in: Capsule())
            .fixedSize()
            .accessibilityLabel(text)
    }
}

// MARK: - Card

struct Card<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Space.m)
            .background(DS.Palette.surface, in: shape)
            .overlay(shape.strokeBorder(DS.Palette.separator, lineWidth: DS.Size.hairline))
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
    }
}

// MARK: - Buttons

struct PrimaryButton: View {
    let title: String
    var icon: String?
    var isLoading = false
    let action: () -> Void

    var body: some View {
        WideButton(
            title: title, icon: icon, isLoading: isLoading,
            foreground: DS.Palette.onAccent, background: DS.Palette.accentFill, action: action
        )
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String?
    var isLoading = false
    let action: () -> Void

    var body: some View {
        WideButton(
            title: title, icon: icon, isLoading: isLoading,
            foreground: DS.Palette.accent, background: DS.Palette.surfaceElevated, action: action
        )
    }
}

struct DestructiveButton: View {
    let title: String
    var icon: String?
    var isLoading = false
    let action: () -> Void

    var body: some View {
        WideButton(
            title: title, icon: icon, isLoading: isLoading,
            foreground: DS.Palette.danger, background: DS.Palette.danger.opacity(DS.Opacity.tint), action: action
        )
    }
}

/// Shared layout of the three button kinds. A loading button cannot be tapped.
private struct WideButton: View {
    let title: String
    let icon: String?
    let isLoading: Bool
    let foreground: Color
    let background: Color
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.xs) {
                if isLoading {
                    ProgressView().tint(foreground)
                } else if let icon {
                    Image(systemName: icon).accessibilityHidden(true)
                }
                Text(title)
            }
            .font(DS.Typography.headline)
            .multilineTextAlignment(.center)
            .foregroundColor(foreground)
            .padding(.horizontal, DS.Space.m)
            .padding(.vertical, DS.Space.xs)
            .frame(maxWidth: .infinity, minHeight: DS.Size.button)
            .background(background, in: RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
            .opacity(isEnabled || isLoading ? 1 : DS.Opacity.disabled)
        }
        .buttonStyle(PressableStyle())
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "\(title), in progress" : title)
    }
}

/// Shrinks slightly while pressed.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? DS.Motion.pressedScale : 1)
            .animation(DS.Motion.snappy, value: configuration.isPressed)
    }
}

// MARK: - Headers and empty states

struct SectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            Text(title)
                .font(DS.Typography.captionStrong)
                .textCase(.uppercase)
                .foregroundColor(DS.Palette.muted)
                .contentTransition(.numericText())
                .animation(DS.Motion.snappy, value: title)
            if let subtitle {
                Text(subtitle)
                    .font(DS.Typography.caption)
                    .textCase(nil)
                    .foregroundColor(DS.Palette.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: DS.Space.m) {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(DS.Palette.accent)
                .frame(width: DS.Size.emptyIcon, height: DS.Size.emptyIcon)
                .background(DS.Palette.accent.opacity(DS.Opacity.tint), in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: DS.Space.xs) {
                Text(title).font(DS.Typography.title)
                Text(message)
                    .font(DS.Typography.callout)
                    .foregroundColor(DS.Palette.muted)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            if let actionTitle {
                PrimaryButton(title: actionTitle, action: action)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(DS.Space.xxl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Feedback

struct LoadingOverlay: View {
    let label: String

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: DS.Space.s) {
                ProgressView().controlSize(.large)
                Text(label).font(DS.Typography.callout)
            }
            .padding(DS.Space.xl)
            .background(DS.Palette.surface, in: RoundedRectangle(cornerRadius: DS.Radius.sheet, style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
    }
}

struct InlineError: View {
    let message: String
    var onDismiss: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: DS.Space.s) {
            Image(systemName: "exclamationmark.octagon.fill").accessibilityHidden(true)
            Text(verbatim: message)
                .font(DS.Typography.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Error: \(message)")
            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(DS.Typography.captionStrong)
                        .frame(width: DS.Size.tapTarget, height: DS.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss error")
            }
        }
        .foregroundColor(DS.Palette.danger)
        .padding(.leading, DS.Space.m)
        .padding(.trailing, onDismiss == nil ? DS.Space.m : DS.Space.xxs)
        .padding(.vertical, onDismiss == nil ? DS.Space.s : DS.Space.xxs)
        .background(
            DS.Palette.danger.opacity(DS.Opacity.tint),
            in: RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
        )
    }
}

struct Toast: View {
    let message: String
    let style: ToastStyle
    var actionTitle: String?
    var action: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: style.icon)
                .foregroundColor(style.tint)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .font(DS.Typography.callout)
                .foregroundColor(DS.Palette.text)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
            if let actionTitle {
                Button(action: action) {
                    Text(actionTitle)
                        .font(DS.Typography.headline)
                        .foregroundColor(DS.Palette.accent)
                        .frame(minWidth: DS.Size.tapTarget, minHeight: DS.Size.tapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, actionTitle == nil ? DS.Space.s : DS.Space.xxs)
        .background(.regularMaterial, in: shape)
        .overlay(shape.strokeBorder(DS.Palette.separator, lineWidth: DS.Size.hairline))
        .shadow(color: .black.opacity(DS.Opacity.tint), radius: DS.Space.s, y: DS.Space.xxs)
        .padding(.horizontal, DS.Space.m)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DS.Radius.sheet, style: .continuous)
    }
}

extension View {
    /// Shows `item` at the top and clears it after its duration.
    func toast(_ item: Binding<ToastItem?>) -> some View {
        modifier(ToastPresenter(item: item))
    }
}

private struct ToastPresenter: ViewModifier {
    @Binding var item: ToastItem?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let item {
                    Toast(message: item.message, style: item.style, actionTitle: item.actionTitle) {
                        // Clear first: the action may show a toast of its own.
                        self.item = nil
                        item.action?()
                    }
                    .id(item.id)
                    .padding(.top, DS.Space.xs)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .onTapGesture { self.item = nil }
                }
            }
            .animation(DS.Motion.snappy, value: item?.id)
            .task(id: item?.id) {
                guard let shown = item else { return }
                UIAccessibility.post(notification: .announcement, argument: shown.message)
                // VoiceOver needs time to read the message and reach its action.
                let duration = shown.duration * (UIAccessibility.isVoiceOverRunning ? 3 : 1)
                try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                if !Task.isCancelled, item?.id == shown.id { item = nil }
            }
    }
}
