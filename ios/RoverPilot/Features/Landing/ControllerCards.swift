import GameController
import SwiftUI

enum ControllerCard {
    case pairing, controls
}

/// How to pair a controller. iOS only pairs them in Settings, so this points the way there.
struct PairingCard: View {
    let close: () -> Void
    let openSettings: () -> Void

    var body: some View {
        SignCard(title: "Pair a controller", close: close) {
            VStack(alignment: .leading, spacing: 8) {
                step(1, "Hold the pairing buttons until the light flashes. On PlayStation that is Create and PS, on Xbox the Pair button.")
                step(2, "Open Settings, then Bluetooth, and tap the controller.")
                step(3, "Come back here. RoverPilot finds it by itself.")
            }
            .frame(maxWidth: 400, alignment: .leading)
        } buttons: {
            Button("Close", action: close)
                .buttonStyle(GameButtonStyle(role: .secondary))
            Button("Open Settings", action: openSettings)
                .buttonStyle(GameButtonStyle())
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").monospacedDigit().fontWeight(.bold)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Which stick and button does what, drawn with the connected controller's own symbols.
struct ControlsCard: View {
    let pad: GCExtendedGamepad?
    let close: () -> Void

    var body: some View {
        let turn = pad?.leftThumbstick.sfSymbolsName ?? "l.joystick"
        let forward = pad?.rightTrigger.sfSymbolsName ?? "r2.button.roundedtop.horizontal"
        let reverse = pad?.leftTrigger.sfSymbolsName ?? "l2.button.roundedtop.horizontal"
        let camera = pad?.rightThumbstick.sfSymbolsName ?? "r.joystick"
        let horn = pad?.buttonA.sfSymbolsName ?? "a.circle"
        let light = pad?.buttonB.sfSymbolsName ?? "b.circle"
        let speed = pad?.buttonX.sfSymbolsName ?? "x.circle"
        let photo = pad?.buttonY.sfSymbolsName ?? "y.circle"
        let menu = pad?.buttonMenu.sfSymbolsName ?? "line.3.horizontal.circle"

        SignCard(title: "Controls", close: close) {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    row(turn, "Turn", spoken: "Left stick, left and right")
                    row(camera, "Camera", spoken: "Right stick, left and right")
                    row(forward, "Forward", spoken: "Hold \(pad?.rightTrigger.localizedName ?? "R2")")
                    row(reverse, "Reverse", spoken: "Hold \(pad?.leftTrigger.localizedName ?? "L2")")
                }
                VStack(alignment: .leading, spacing: 8) {
                    row(horn, "Horn", spoken: "Hold \(pad?.buttonA.localizedName ?? "A")")
                    row(light, "Light", spoken: "Press \(pad?.buttonB.localizedName ?? "B")")
                    row(speed, "Speed", spoken: "Press \(pad?.buttonX.localizedName ?? "X") for the next speed")
                    row(photo, "Photo", spoken: "Press \(pad?.buttonY.localizedName ?? "Y")")
                    row(menu, "Disconnect", spoken: "Press \(pad?.buttonMenu.localizedName ?? "Menu")")
                }
            }
        } buttons: {
            Button("Got it", action: close)
                .buttonStyle(GameButtonStyle())
        }
    }

    private func row(_ symbol: String, _ action: String, spoken: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 38, height: 24)  // fits every symbol, so the words and rows line up
            Text(action)
        }
        .accessibilityElement()
        .accessibilityLabel("\(action): \(spoken)")
    }
}

/// The same road sign as the disconnect question.
private struct SignCard<Content: View, Buttons: View>: View {
    let title: String
    let close: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        let sign = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ZStack {
            Color.ink.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 0) {
                Text(title)
                    .font(.sign(46))
                    .accessibilityAddTraits(.isHeader)
                content
                    .font(.subheadline.weight(.medium))
                    .padding(.bottom, 18)
                HStack(spacing: 14) { buttons }
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 32)
            .padding(.top, 24)
            .padding(.bottom, 20)
            .background {
                sign.fill(Color.horn)
                sign.inset(by: 7).strokeBorder(Color.ink, lineWidth: 3)
            }
        }
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }
}

#Preview("Pairing", traits: .landscapeLeft) {
    PairingCard(close: {}, openSettings: {})
}

#Preview("Controls", traits: .landscapeLeft) {
    ControlsCard(pad: nil) {}
}
