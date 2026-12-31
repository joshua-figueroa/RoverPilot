import SwiftUI

struct DriveView: View {
    let disconnect: () -> Void

    @State private var controller: DriveController
    @Environment(\.scenePhase) private var scenePhase

    init(rover: RoverConnection, disconnect: @escaping () -> Void) {
        self.disconnect = disconnect
        _controller = State(initialValue: DriveController(rover: rover))
    }

    var body: some View {
        ZStack {
            VideoScreen(video: controller.video)
            GeometryReader { space in
                let stick = min(176, space.size.height - 96)
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom, spacing: 20) {
                        Joystick(axis: .horizontal, size: stick, value: $controller.steer)
                        Spacer(minLength: 0)
                        middle
                        Spacer(minLength: 0)
                        Joystick(axis: .vertical, size: stick, value: $controller.throttle)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 4)
        }
        .background(Color.ink.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .task { await controller.run() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            controller.finish()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { controller.resume() } else { controller.pause() }
        }
        .sensoryFeedback(.warning, trigger: controller.state) { _, now in now == .letGo || now == .reconnecting }
    }

    private var topBar: some View {
        ZStack(alignment: .top) {
            StatusPill(state: controller.state)
            HStack {
                SpeedPicker(speed: $controller.speed)
                Spacer()
                DisconnectButton(action: disconnect)
            }
        }
    }

    private var middle: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                HornButton(isHeld: $controller.isHornHeld)
                    .disabled(!controller.canUseHorn)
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

private struct StatusPill: View {
    let state: DriveController.State

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(state == .ready ? Color.green : .orange).frame(width: 10)
            Text(text).font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(Color.paper)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Color.ink.opacity(0.7), in: .capsule)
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
