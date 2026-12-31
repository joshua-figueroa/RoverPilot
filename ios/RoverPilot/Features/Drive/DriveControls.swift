import SwiftUI

/// Moves along one axis and springs back when released. It lights up while it is moving the rover.
struct Joystick: View {
    let axis: Axis
    let size: CGFloat
    let canDrive: Bool
    @Binding var value: Double?

    // Gesture state also resets when iOS cancels a touch, so a joystick can never stick.
    @GestureState private var push: Double?

    static let deadZone = 0.12

    var body: some View {
        let reach = size * 0.32
        let offset = (push ?? 0) * reach
        let isMoving = canDrive && push.map { withDeadZone($0, Self.deadZone) != 0 } == true

        ZStack {
            Circle().fill(Color.ink.opacity(0.55))
            Circle().strokeBorder(isMoving ? Color.horn : Color.paper.opacity(0.45), lineWidth: isMoving ? 4 : 2)
            Capsule()
                .fill(Color.paper.opacity(0.35))
                .frame(width: axis == .horizontal ? size * 0.74 : 4, height: axis == .horizontal ? 4 : size * 0.74)
            Circle()
                .fill(isMoving ? Color.horn : Color.paper)
                .frame(width: size * 0.36)
                .offset(x: axis == .horizontal ? offset : 0, y: axis == .vertical ? -offset : 0)
                .animation(push == nil ? .snappy(duration: 0.15) : nil, value: push)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($push) { touch, push, _ in
                    let distance = axis == .horizontal ? touch.location.x - size / 2 : size / 2 - touch.location.y
                    push = max(-1, min(1, distance / reach))
                }
        )
        .onChange(of: push) { value = push.map { withDeadZone($0, Self.deadZone) } }
        .onDisappear { value = nil }
        .accessibilityElement()
        .accessibilityLabel(axis == .horizontal ? "Steer left and right" : "Drive forward and back")
    }
}

/// Turns the camera and stays where it is left.
struct CameraSlider: View {
    @Binding var value: Double

    private static let deadZone = 0.06

    var body: some View {
        GeometryReader { space in
            let reach = (space.size.width - 52) / 2
            ZStack {
                Capsule().fill(Color.ink.opacity(0.55))
                Capsule().strokeBorder(Color.paper.opacity(0.45), lineWidth: 2)
                Capsule().fill(Color.paper.opacity(0.35)).frame(height: 4).padding(.horizontal, 24)
                Capsule().fill(Color.paper.opacity(0.35)).frame(width: 2, height: 24)
                Circle()
                    .fill(Color.paper)
                    .frame(width: 44)
                    .overlay { Image(systemName: "camera.fill").foregroundStyle(Color.ink) }
                    .offset(x: value * reach)
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { touch in
                    let push = max(-1, min(1, (touch.location.x - space.size.width / 2) / reach))
                    value = withDeadZone(push, Self.deadZone)
                }
            )
        }
        .frame(height: 52)
        .accessibilityElement()
        .accessibilityLabel("Turn camera")
        .accessibilityValue(value == 0 ? "Centre" : "\(Int(abs(value * 60))) degrees \(value > 0 ? "right" : "left")")
        .accessibilityAdjustableAction { value = max(-1, min(1, value + ($0 == .increment ? 0.25 : -0.25))) }
    }
}

/// Sounds for as long as it is held.
struct HornButton: View {
    // Only dims. Disabling it would drop the press, and the horn has to carry on after a brief weak moment.
    let isReady: Bool
    @Binding var isHeld: Bool

    @GestureState private var isPressed = false

    var body: some View {
        ControlFace(title: "Horn", icon: "speaker.wave.2.fill", fill: .horn, ink: .ink)
            .brightness(isPressed ? 0.15 : 0)
            .scaleEffect(isPressed ? 0.96 : 1)
            .opacity(isReady ? 1 : 0.5)
            .gesture(DragGesture(minimumDistance: 0).updating($isPressed) { _, pressed, _ in pressed = true })
            .onChange(of: isPressed) { isHeld = isPressed }
            .sensoryFeedback(.impact, trigger: isPressed) { _, pressed in pressed }
            .accessibilityElement()
            .accessibilityLabel("Horn")
            .accessibilityAddTraits(.isButton)
    }
}

struct LightButton: View {
    @Binding var isOn: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button { isOn.toggle() } label: {
            ControlFace(
                title: "Light", icon: isOn ? "headlight.high.beam.fill" : "headlight.high.beam",
                fill: isOn ? .paper : .ink.opacity(0.7), ink: isOn ? .ink : .paper
            )
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct ControlFace: View {
    let title: String
    let icon: String
    let fill: Color
    let ink: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        HStack(spacing: 8) {
            Image(systemName: icon).font(.body.weight(.semibold))
            Text(title).font(.sign(26)).offset(y: 3)
        }
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(fill, in: shape)
        .overlay { shape.strokeBorder(Color.paper.opacity(0.45), lineWidth: 2) }
        .contentShape(shape)
    }
}

struct DisconnectButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            IconFace {
                Image(systemName: "rectangle.portrait.and.arrow.right").font(.system(size: 22, weight: .semibold))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Disconnect")
    }
}

/// Each tap moves on to the next speed, and the needle shows which one it is.
struct SpeedButton: View {
    @Binding var speed: DriveController.Speed

    var body: some View {
        Button { speed = speed.next } label: { IconFace { SpeedGauge(speed: speed) } }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: speed)
            .accessibilityLabel("Speed")
            .accessibilityValue(speed.title)
    }
}

/// Drawn here because the needle in Apple's gauge symbols is too small to read while driving.
private struct SpeedGauge: View {
    let speed: DriveController.Speed

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.72)
                .stroke(style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .rotationEffect(.degrees(140.4))  // puts the gap at the bottom
            Circle().frame(width: 5)
            Capsule()
                .frame(width: 2.6, height: 8)
                .offset(y: -4)
                .rotationEffect(speed.needle)
        }
        .foregroundStyle(speed.color)
        .frame(width: 24, height: 24)
        .offset(y: 2)
        .animation(.snappy(duration: 0.15), value: speed)
    }
}

private struct IconFace<Icon: View>: View {
    @ViewBuilder let icon: Icon

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        icon
            .foregroundStyle(Color.paper)
            .frame(width: 50, height: 50)
            .background(Color.ink.opacity(0.7), in: shape)
            .overlay { shape.strokeBorder(Color.paper.opacity(0.45), lineWidth: 2) }
            .contentShape(shape)
    }
}

private extension DriveController.Speed {
    var next: Self {
        switch self {
        case .slow: .mid
        case .mid: .fast
        case .fast: .slow
        }
    }

    var title: String {
        switch self {
        case .slow: "Slow"
        case .mid: "Mid"
        case .fast: "Fast"
        }
    }

    var color: Color {
        switch self {
        case .slow: .horn
        case .mid: Color(red: 1.00, green: 0.59, blue: 0.20)
        case .fast: Color(red: 1.00, green: 0.32, blue: 0.28)
        }
    }

    var needle: Angle {
        switch self {
        case .slow: .degrees(-60)
        case .mid: .zero
        case .fast: .degrees(60)
        }
    }
}

func withDeadZone(_ push: Double, _ zone: Double) -> Double {
    let past = max(0, abs(push) - zone) / (1 - zone)
    return push < 0 ? -past : past
}
