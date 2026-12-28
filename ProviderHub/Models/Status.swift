import Foundation

/// Where a provider stands after its last check.
enum CheckState: String, Hashable {
    case unchecked, running, passed, failed

    init(passed: Bool?) {
        switch passed {
        case .some(true): self = .passed
        case .some(false): self = .failed
        case .none: self = .unchecked
        }
    }

    var label: String {
        switch self {
        case .unchecked: return "Not checked"
        case .running: return "Checking"
        case .passed: return "Passed"
        case .failed: return "Failed"
        }
    }
}

enum ToastStyle: Hashable {
    case info, success, warning, error
}

/// A short message shown at the top of the screen, with at most one action.
struct ToastItem: Identifiable {
    static let standardDuration: TimeInterval = 2.5
    static let actionDuration: TimeInterval = 5

    let id = UUID()
    let message: String
    let style: ToastStyle
    let actionTitle: String?
    let action: (@MainActor () -> Void)?

    init(
        _ message: String,
        style: ToastStyle = .info,
        actionTitle: String? = nil,
        action: (@MainActor () -> Void)? = nil
    ) {
        self.message = message
        self.style = style
        self.actionTitle = actionTitle
        self.action = action
    }

    /// Toasts with an action stay longer, so there is time to use it.
    var duration: TimeInterval { action == nil ? Self.standardDuration : Self.actionDuration }
}
