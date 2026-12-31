import SwiftUI

struct LandingView: View {
    let status: RoverConnection.Status
    let model: RoverModel
    let gamepad: GamepadInput
    /// Drops the text and buttons, so screen readers cannot reach them behind the drive screen.
    var isCovered = false
    let startDriving: () -> Void

    @State private var card: ControllerCard?
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var connected: Bool { status == .connected }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if !isCovered {
                    title
                    message
                    controllerLine
                        .padding(.bottom, 12)
                    buttons
                }
            }
            .frame(maxWidth: 360, alignment: .leading)
            .layoutPriority(1)

            RoverStage(rover: model, awake: connected)
                .aspectRatio(0.85, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // On top of the safe area, to leave room beside the Dynamic Island.
        .padding(.leading, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(connected ? Color.ink : Color.paper)
        .background((connected ? Color.horn : Color.night).ignoresSafeArea())
        .accessibilityHidden(card != nil)
        .overlay {
            if let card, !isCovered {
                Group {
                    switch card {
                    case .pairing: PairingCard(close: { self.card = nil }, openSettings: openSettings)
                    case .controls: ControlsCard(pad: gamepad.pad) { self.card = nil }
                    }
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.08)))
            }
        }
        .animation(.snappy(duration: 0.2), value: card)
        .animation(.easeOut(duration: 0.5), value: connected)
        // Shows the controls at the moment a controller connects, but never on top of the drive screen.
        .onChange(of: gamepad.isConnected) {
            card = gamepad.isConnected && !isCovered ? .controls : nil
        }
        .onChange(of: isCovered) { card = nil }
        .environment(\.colorScheme, connected ? .light : .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sensoryFeedback(.success, trigger: connected) { _, now in now }
    }

    private var title: some View {
        Text("RoverPilot")
            .font(.sign(118))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .offset(x: -4)  // lines the R up with the text below
            .accessibilityAddTraits(.isHeader)
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(copy.title)
            } icon: {
                Image(systemName: copy.icon)
                    .symbolEffect(.variableColor.iterative, isActive: status == .searching)
            }
            .font(.headline)
            Text(copy.detail)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Says a controller is welcome, then that one is connected. Opens how to pair, then the controls.
    private var controllerLine: some View {
        Button {
            card = gamepad.isConnected ? .controls : .pairing
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "gamecontroller.fill")
                Text(gamepad.isConnected ? "Controller connected" : "Plays best with a controller")
                Image(systemName: "chevron.right").font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(gamepad.isConnected ? "Shows the controls" : "Shows how to pair one")
    }

    private var buttons: some View {
        HStack(spacing: 14) {
            Button("Start driving", action: startDriving)
                .buttonStyle(GameButtonStyle())
                .disabled(!connected)
            if !connected {
                Button("Open Settings", action: openSettings)
                    .buttonStyle(GameButtonStyle(role: .secondary))
            }
        }
    }

    private func openSettings() {
        // Apple has no public link to the main Settings screen, only to this app's own page, so that is the backup.
        openURL(URL(string: "App-prefs:")!) { opened in
            if !opened { openURL(URL(string: UIApplication.openSettingsURLString)!) }
        }
    }

    private var copy: (icon: String, title: String, detail: String) {
        let join = "Turn the rover on and join its RoverPilot Wi-Fi."
        return switch status {
        case .searching:
            ("wifi", "Looking for your rover", join)
        case .noWiFi:
            ("wifi.slash", "Not on Wi-Fi", join)
        case .notFound:
            ("wifi.exclamationmark", "Rover not found", join)
        case .localNetworkOff:
            ("lock.fill", "Local network access is off", "Turn on Local Network for RoverPilot in Settings.")
        case .connected:
            ("checkmark.circle.fill", "Rover connected", "Put it on the floor and you’re ready to go.")
        }
    }
}

#Preview("Not found", traits: .landscapeLeft) {
    LandingView(status: .notFound, model: RoverModel(), gamepad: GamepadInput()) {}
}

#Preview("Connected", traits: .landscapeLeft) {
    LandingView(status: .connected, model: RoverModel(), gamepad: GamepadInput()) {}
}
