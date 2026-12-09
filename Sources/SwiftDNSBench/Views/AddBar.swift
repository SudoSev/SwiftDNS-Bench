import SwiftUI

/// The library screens' field with a + button; Return adds too.
struct AddBar: View {
    let placeholder: String
    let buttonLabel: String
    @Binding var text: String
    let add: () -> Void
    @Environment(\.textScale) private var scale

    var body: some View {
        let canAdd = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        HStack(spacing: 10) {
            TextField(placeholder, text: $text)
                .accessibilityLabel(placeholder)
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .frame(height: 34 * scale)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1) }
                .onSubmit(add)
            Button(action: add) {
                Image(systemName: "plus")
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(width: 36 * scale, height: 34 * scale)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)
            .opacity(canAdd ? 1 : 0.5)
            .accessibilityLabel(buttonLabel)
        }
        .padding(.vertical, 10)
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
    }
}
