import SwiftUI

struct ProtocolBadge: View {
    let proto: DNSProtocol

    var body: some View {
        Text(proto.shortTitle)
            .appFont(.secondary)
            .fontWeight(.semibold)
            .foregroundStyle(Palette.protocolText(proto))
            .padding(.vertical, 3)
            .padding(.horizontal, 10)
            .background(Palette.protocolFill(proto), in: RoundedRectangle(cornerRadius: 6))
    }
}

struct YourDNSBadge: View {
    var body: some View {
        Text("Your DNS")
            .appFont(.secondary)
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.vertical, 2)
            .padding(.horizontal, 8)
            .background(Color.accentColor, in: Capsule())
            .fixedSize()
    }
}

/// A bar filling `fraction` of the available width.
struct ScoreBar: View {
    let fraction: Double
    let colorHex: String?
    @Environment(\.textScale) private var scale

    var body: some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: colorHex ?? "#636366"))
                .frame(width: geo.size.width * min(1, max(0, fraction)))
        }
        .frame(height: 16 * scale)
        .accessibilityHidden(true)
    }

    /// The score that fills a bar: the slowest, but at most 3x the fastest, so one very slow server
    /// doesn't squash every other bar to a sliver.
    static func fullWidthScore(_ results: [ServerResult]) -> Double {
        let scores = results.map(\.score).filter(\.isFinite)
        guard let fastest = scores.min(), let slowest = scores.max(), fastest > 0 else { return 1 }
        return min(slowest, fastest * 3)
    }
}

/// The hero card's buttons: an outlined rounded rectangle, as in the mocks.
struct OutlineButtonStyle: ButtonStyle {
    var height: CGFloat = 44
    @Environment(\.textScale) private var scale

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .lineLimit(1)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: height * scale)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.secondary, lineWidth: 1.5) }
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
