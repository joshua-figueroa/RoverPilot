import SwiftUI

extension Color {
    static let ink = Color(red: 0.08, green: 0.09, blue: 0.10)
    static let paper = Color(red: 0.93, green: 0.95, blue: 0.95)
    static let night = Color(red: 0.13, green: 0.22, blue: 0.31)
    static let horn = Color(red: 1.00, green: 0.81, blue: 0.39)
}

extension Font {
    // Road sign lettering. It comes with iOS.
    static func sign(_ size: CGFloat) -> Font {
        .custom("DINCondensed-Bold", fixedSize: size)
    }
}

// A chunky key that sinks when pressed.
struct GameButtonStyle: ButtonStyle {
    enum Role {
        case primary, secondary
    }

    var role = Role.primary

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let depth: CGFloat = 6
        let face = role == .primary ? Color(red: 0.17, green: 0.20, blue: 0.23) : Color(red: 0.25, green: 0.39, blue: 0.52)
        let edge = role == .primary ? Color.ink : Color(red: 0.07, green: 0.13, blue: 0.19)
        let drop = !isEnabled ? depth / 2 : configuration.isPressed ? depth : 0

        configuration.label
            .font(.sign(32))
            .fixedSize()
            .offset(y: 4)  // this font sits high in its line
            .foregroundStyle(isEnabled ? Color.paper : Color.paper.opacity(0.6))
            .padding(.horizontal, 22)
            .frame(minHeight: 54)
            .background(isEnabled ? face : Color.paper.opacity(0.12), in: shape)
            .offset(y: drop)
            .background {
                if isEnabled { shape.fill(edge).offset(y: depth) }
            }
            .padding(.bottom, depth)
            .contentShape(shape)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
    }
}
