import UIKit

@MainActor
enum Haptics {
    static func checkStarted() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func checkFinished(passed: Bool) {
        UINotificationFeedbackGenerator().notificationOccurred(passed ? .success : .warning)
    }
    static func tabChanged() { UISelectionFeedbackGenerator().selectionChanged() }
}
