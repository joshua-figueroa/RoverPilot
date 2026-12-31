import SwiftUI

struct DriveView: View {
    let gamepad: GamepadInput
    let disconnect: () -> Void

    @State private var controller: DriveController
    @State private var isAskingToDisconnect = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The rover stands still while the app is not in front or the question covers the controls.
    private var isPaused: Bool { scenePhase != .active || isAskingToDisconnect }

    init(rover: RoverConnection, gamepad: GamepadInput, disconnect: @escaping () -> Void) {
        self.gamepad = gamepad
        self.disconnect = disconnect
        _controller = State(initialValue: DriveController(rover: rover, gamepad: gamepad))
    }

    var body: some View {
        ZStack {
            VideoScreen(video: controller.video)
            GeometryReader { space in
                let stick = min(176, space.size.height - 96)
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    // A controller's sticks take over from the joysticks on screen.
                    let showsJoysticks = !gamepad.isConnected
                    HStack(alignment: .bottom, spacing: 20) {
                        if showsJoysticks {
                            Joystick(axis: .horizontal, size: stick, canDrive: controller.canDrive, value: $controller.steer)
                        }
                        Spacer(minLength: 0)
                        middle
                        Spacer(minLength: 0)
                        if showsJoysticks {
                            Joystick(axis: .vertical, size: stick, canDrive: controller.canDrive, value: $controller.throttle)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 4)
            .accessibilityHidden(isAskingToDisconnect)

            if isAskingToDisconnect {
                DisconnectPopup(cancel: { isAskingToDisconnect = false }, disconnect: disconnect)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.08)))
            }
        }
        .animation(.snappy(duration: 0.2), value: isAskingToDisconnect)
        .background(Color.ink.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .task { await controller.run() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            controller.finish()
        }
        .onChange(of: isPaused) {
            if isPaused { controller.pause() } else { controller.resume() }
        }
        .sensoryFeedback(.warning, trigger: controller.state) { _, now in now == .letGo || now == .reconnecting }
    }

    private var topBar: some View {
        ZStack(alignment: .top) {
            StatusSign(state: controller.state)
            HStack {
                SpeedPicker(speed: $controller.speed)
                Spacer()
                DisconnectButton { isAskingToDisconnect = true }
            }
        }
    }

    private var middle: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                HornButton(isReady: controller.canDrive, isHeld: $controller.isHornHeld)
                LightButton(isOn: $controller.isLightOn)
                    .disabled(!controller.canUseLight)
            }
            CameraSlider(value: $controller.pan)
        }
        .frame(maxWidth: 280)
    }
}

private struct VideoScreen: View {
    let video: VideoFeed

    var body: some View {
        ZStack {
            if let picture = video.picture {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .scaledToFit()
                    // A frozen picture must not look live.
                    .opacity(video.isLive ? 1 : 0.3)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

/// Quiet while all is well, and a yellow warning sign when it is not.
private struct StatusSign: View {
    let state: DriveController.State

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let isWarning = state != .ready
        HStack(spacing: 8) {
            if isWarning {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 16))
            } else {
                Circle().fill(Color.green).frame(width: 10)
            }
            Text(text).font(.sign(24)).offset(y: 3)
        }
        .foregroundStyle(isWarning ? Color.ink : Color.paper)
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(isWarning ? Color.horn : Color.ink.opacity(0.7), in: shape)
        .overlay { shape.strokeBorder(isWarning ? Color.ink : Color.paper.opacity(0.45), lineWidth: 2) }
        .accessibilityElement(children: .combine)
    }

    private var text: String {
        switch state {
        case .ready: "Connected"
        case .noVideo: "Connected, no video"
        case .reconnecting: "Reconnecting"
        case .weak: "Weak connection"
        case .busy: "Another phone is driving"
        case .letGo: "Let go of both joysticks"
        }
    }
}
