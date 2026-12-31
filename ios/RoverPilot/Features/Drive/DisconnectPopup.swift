import SwiftUI

/// A road sign that asks before leaving. Only its buttons close it, because thumbs rest on the joysticks behind it.
struct DisconnectPopup: View {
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
                    Button("Keep driving", action: cancel)
                        .buttonStyle(GameButtonStyle(role: .secondary))
                    Button("Disconnect", action: disconnect)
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
}

#Preview(traits: .landscapeLeft) {
    DisconnectPopup(cancel: {}, disconnect: {})
}
