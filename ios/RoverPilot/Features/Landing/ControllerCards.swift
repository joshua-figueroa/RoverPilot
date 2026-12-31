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
        let leftStick = pad?.leftThumbstick.sfSymbolsName ?? "l.joystick"
        let rightStick = pad?.rightThumbstick.sfSymbolsName ?? "r.joystick"
        let left = pad?.leftShoulder.sfSymbolsName ?? "l1.button.roundedbottom.horizontal"
        let right = pad?.rightShoulder.sfSymbolsName ?? "r1.button.roundedbottom.horizontal"
        let horn = pad?.buttonA.sfSymbolsName ?? "a.circle"
        let light = pad?.buttonB.sfSymbolsName ?? "b.circle"

        SignCard(title: "Controls", close: close) {
            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        row([leftStick], "Steer", spoken: "Left stick, left and right")
                        row([rightStick], "Drive", spoken: "Right stick, up and down")
                        row([horn], "Horn", spoken: "Hold \(pad?.buttonA.localizedName ?? "A")")
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        row([left, right], "Turn camera", wide: true, spoken: "Hold a shoulder button")
                        row([left, right], "Centre camera", wide: true, spoken: "Both shoulder buttons together", joined: true)
                        row([light], "Light", wide: true, spoken: "Press \(pad?.buttonB.localizedName ?? "B")")
                    }
                }
                Text("Speed stays on screen.")
                    .font(.footnote.weight(.medium))
            }
        } buttons: {
            Button("Got it", action: close)
                .buttonStyle(GameButtonStyle())
        }
    }

    private func row(_ symbols: [String], _ action: String, wide: Bool = false, spoken: String, joined: Bool = false) -> some View {
        // Wide enough for its column's symbols, so the words line up.
        let width: CGFloat = wide ? 76 : 30
        return HStack(spacing: 10) {
            HStack(spacing: 3) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { index, symbol in
                    if joined, index > 0 { Text("+").font(.caption.weight(.bold)) }
                    Image(systemName: symbol)
                }
            }
            .font(.title3)
            .frame(width: width, alignment: .leading)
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
