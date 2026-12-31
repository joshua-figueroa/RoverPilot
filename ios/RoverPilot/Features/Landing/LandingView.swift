import SwiftUI

struct LandingView: View {
    let status: RoverConnection.Status
    let model: RoverModel
    /// Drops the text and buttons, so screen readers cannot reach them behind the drive screen.
    var isCovered = false
    let startDriving: () -> Void

    @Environment(\.openURL) private var openURL

    private var connected: Bool { status == .connected }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if !isCovered {
                    title
                    message
                        .padding(.bottom, 24)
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
        .animation(.easeOut(duration: 0.5), value: connected)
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
    LandingView(status: .notFound, model: RoverModel()) {}
}

#Preview("Connected", traits: .landscapeLeft) {
    LandingView(status: .connected, model: RoverModel()) {}
}
