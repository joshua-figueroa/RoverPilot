import GameController
import SwiftUI

/// A road sign that asks before leaving. Only its buttons close it, because thumbs rest on the joysticks behind it.
struct DisconnectPopup: View {
    /// Shows which buttons answer, when a controller is connected.
    let pad: GCExtendedGamepad?
    let cancel: () -> Void
    let disconnect: () -> Void

    var body: some View {
        let sign = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ZStack {
            Color.ink.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 0) {
                Text("Disconnect?")
                    .font(.sign(52))
                    .accessibilityAddTraits(.isHeader)
                Text("The rover has stopped and is waiting for you.")
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 20)
                HStack(spacing: 14) {
                    Button(action: cancel) { answer("Keep driving", pad?.buttonB) }
                        .buttonStyle(GameButtonStyle(role: .secondary))
                    Button(action: disconnect) { answer("Disconnect", pad?.buttonA) }
                        .buttonStyle(GameButtonStyle())
                }
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 32)
            .padding(.top, 28)
            .padding(.bottom, 24)
            .background {
                sign.fill(Color.horn)
                sign.inset(by: 7).strokeBorder(Color.ink, lineWidth: 3)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, cancel)
    }

    private func answer(_ title: String, _ button: GCControllerButtonInput?) -> some View {
        HStack(spacing: 10) {
            if let symbol = button?.sfSymbolsName {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .semibold))
                    .offset(y: -4)  // undoes the shift the lettering needs
                    .accessibilityHidden(true)
            }
            Text(title)
        }
    }
}

#Preview(traits: .landscapeLeft) {
    DisconnectPopup(pad: nil, cancel: {}, disconnect: {})
}
