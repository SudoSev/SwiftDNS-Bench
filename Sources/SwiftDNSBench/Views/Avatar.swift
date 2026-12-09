import SwiftUI

struct Avatar: View {
    let name: String
    let colorHex: String?
    let size: CGFloat
    @Environment(\.textScale) private var scale

    var body: some View {
        Text(ServerList.avatarInitials(name))
            .font(.system(size: max(12, size * 0.4) * scale, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: colorHex ?? "#636366"), in: Circle())
            .accessibilityHidden(true)
    }
}
