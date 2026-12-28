import SwiftUI
import UIKit

/// Every spacing, size, color, font and animation the app uses.
enum DS {
    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let small: CGFloat = 10
        static let card: CGFloat = 14
        static let sheet: CGFloat = 20
        static let pill: CGFloat = 999
    }

    enum Size {
        static let dot: CGFloat = 10
        static let tapTarget: CGFloat = 44
        static let button: CGFloat = 52
        static let row: CGFloat = 64
        static let emptyIcon: CGFloat = 72
        static let editor: CGFloat = 240
        static let hairline: CGFloat = 1
    }

    enum Opacity {
        static let tint = 0.14
        static let disabled = 0.45
        static let scrim = 0.25
    }

    enum Palette {
        static let background = adaptive(light: 0xF4F5F9, dark: 0x0B0D13)
        static let surface = adaptive(light: 0xFFFFFF, dark: 0x151822)
        static let surfaceElevated = adaptive(light: 0xEDEFF5, dark: 0x1F2330)
        static let separator = adaptive(light: 0xDFE2EA, dark: 0x282D3B)
        /// For text and icons. Lighter in dark mode so it stays readable.
        static let accent = adaptive(light: 0x4F46E5, dark: 0x929BFA)
        /// For filled buttons. White text is readable on it in both modes.
        static let accentFill = adaptive(light: 0x4F46E5, dark: 0x5B54EA)
        static let onAccent = Color.white
        static let success = adaptive(light: 0x15803D, dark: 0x4ADE80)
        static let warning = adaptive(light: 0xB45309, dark: 0xFBBF24)
        static let danger = adaptive(light: 0xB91C1C, dark: 0xF87171)
        static let text = Color(uiColor: .label)
        static let muted = adaptive(light: 0x5B6172, dark: 0x9BA2B4)

        private static func adaptive(light: UInt32, dark: UInt32) -> Color {
            Color(uiColor: UIColor { traits in
                UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
            })
        }
    }

    /// Built on text styles, so everything follows Dynamic Type.
    enum Typography {
        static let title = Font.system(.title2, design: .rounded).weight(.bold)
        static let headline = Font.system(.headline, design: .rounded)
        static let body = Font.body
        static let callout = Font.callout
        static let caption = Font.caption
        static let captionStrong = Font.caption.weight(.semibold)
        static let mono = Font.system(.caption, design: .monospaced)
        static let monoBody = Font.system(.callout, design: .monospaced)
        /// Point size of the JSON editor before Dynamic Type scaling.
        static let editorSize: CGFloat = 15
    }

    enum Motion {
        // Animation.snappy needs iOS 17, so this spring stands in for it.
        static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.86)
        static let fade = Animation.easeOut(duration: 0.2)
        static let pulse = Animation.easeInOut(duration: 0.8).repeatForever(autoreverses: true)
        static let pressedScale: CGFloat = 0.98
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension ToastStyle {
    var tint: Color {
        switch self {
        case .info: return DS.Palette.accent
        case .success: return DS.Palette.success
        case .warning: return DS.Palette.warning
        case .error: return DS.Palette.danger
        }
    }

    var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
}

extension CheckState {
    var tint: Color {
        switch self {
        case .unchecked: return DS.Palette.muted
        case .running: return DS.Palette.accent
        case .passed: return DS.Palette.success
        case .failed: return DS.Palette.danger
        }
    }

    var icon: String {
        switch self {
        case .unchecked: return "circle.dashed"
        case .running: return "arrow.triangle.2.circlepath"
        case .passed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }
}
