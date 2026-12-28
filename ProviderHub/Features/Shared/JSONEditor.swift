import SwiftUI

/// The monospaced text area used to paste and edit specs.
struct JSONEditor: View {
    @Binding var text: String
    let label: String

    @ScaledMetric(relativeTo: .body) private var fontSize = DS.Typography.editorSize

    var body: some View {
        TextEditor(text: $text)
            .font(.system(size: fontSize, design: .monospaced))
            .scrollContentBackground(.hidden)
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(DS.Space.xs)
            .background(
                DS.Palette.surfaceElevated,
                in: RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
            )
            .accessibilityLabel(label)
    }
}
