import Foundation
import GameController
import Observation

/// Turns the controls into commands. The timing and stop rules match the rover's own web page.
@Observable
final class DriveController {
    enum Speed: Int {
        case slow = 40, mid = 70, fast = 100

        var next: Self {
            switch self {
            case .slow: .mid
            case .mid: .fast
            case .fast: .slow
            }
        }
    }

    enum State {
        case ready, noVideo, reconnecting, weak, busy, letGo
    }

    // Joysticks run from -1 to 1, with right and forward positive. They are nil when not touched.
    var steer: Double?
    var throttle: Double?
    var pan = 0.0 {
        didSet { panToSend = Int((pan * 60).rounded()) }
    }
    var speed = Speed.mid
    var isHornHeld = false {
        didSet {
            guard isHornHeld, !oldValue else { return }
            isHornDue = true
            if !isPaused { sendExtra() }  // at once, not on the next turn
        }
    }
    var isLightOn = false {
        didSet { nextLight = .now }
    }

    /// The rover stands still while the app is not in front.
    @ObservationIgnored var isInFront = true {
        didSet { if isInFront { resume() } else { pause() } }
    }
    /// While the question is open the rover stands still, and the controller answers it instead of driving.
    private(set) var isAskingToLeave = false
    private(set) var hasLeft = false
    /// True while iOS asks to allow photos. That covers the video but does not count as leaving the front.
    @ObservationIgnored private var isAskingForPhotos = false
    /// What came of the last photo, shown for a moment.
    private(set) var photoNote: PhotoSaver.Result?

    private(set) var state = State.reconnecting
    var canDrive: Bool { state == .ready || state == .noVideo }
    var canUseLight: Bool { canDrive || state == .letGo }

    let video = VideoFeed()

    private static let sendEvery = Duration.milliseconds(50)
    private static let lateAfter = Duration.milliseconds(300)
    private static let videoLostAfter = Duration.seconds(1)
    private static let reconnectAfter = Duration.seconds(2)
    private static let maxWaiting = 4

    private let rover: RoverConnection
    private let gamepad: GamepadInput
    @ObservationIgnored private var hasGamepad = false
    @ObservationIgnored private var wasPadHorn = false
    /// Buttons that are still down, so each press counts once.
    @ObservationIgnored private var heldButtons: Set<ObjectIdentifier> = []
    private let rumble = Rumble()
    @ObservationIgnored private var nextWeakBuzz = ContinuousClock.now
    @ObservationIgnored private var photo: Task<Void, Never>?
    /// True while the right stick turns the camera, so letting go centres it once and then leaves the slider alone.
    @ObservationIgnored private var isPadTurningCamera = false
    @ObservationIgnored private var isPaused = false
    @ObservationIgnored private var isLinked = false
    @ObservationIgnored private var isBusy = false
    /// Set when it is not safe to go on. Clears once steering and driving are both released.
    @ObservationIgnored private var isBlocked = false
    /// Commands the rover has not answered. Limited, so old commands never pile up and move it late.
    @ObservationIgnored private var waiting = 0
    @ObservationIgnored private var lastReply = ContinuousClock.now
    @ObservationIgnored private var nextLight = ContinuousClock.now
    @ObservationIgnored private var nextHorn = ContinuousClock.now
    /// A press that has not been sent yet, so even a quick tap sounds.
    @ObservationIgnored private var isHornDue = false
    @ObservationIgnored private var isExtraTurn = true
    /// The newest camera angle. It waits here until the link is good, so the camera cannot stay off centre.
    @ObservationIgnored private var panToSend: Int?
    @ObservationIgnored private var hasTurnedCamera = false

    private var isHeld: Bool { steer != nil || throttle != nil }

    init(rover: RoverConnection, gamepad: GamepadInput) {
        self.rover = rover
        self.gamepad = gamepad
    }

    func run() async {
        rover.onReply = { [weak self] in self?.received($0) }
        async let feed: Void = video.run()
        while !Task.isCancelled {
            if isAskingToLeave, isInFront { readAnswer() } else if !isPaused { step() }
            try? await Task.sleep(for: Self.sendEvery)
        }
        await feed
    }

    /// Stops the rover and sends nothing more until `resume`.
    private func pause() {
        guard !isPaused else { return }
        isPaused = true
        isHornHeld = false
        isHornDue = false
        wasPadHorn = false
        rover.send("S")
    }

    private func resume() {
        guard isPaused, isInFront, !isAskingToLeave, !isAskingForPhotos else { return }
        isPaused = false
        isLinked = false
        ignoreHeldButtons()
    }

    func askToLeave() {
        pause()
        ignoreHeldButtons()
        isAskingToLeave = true
    }

    func keepDriving() {
        isAskingToLeave = false
        resume()
    }

    func leave() {
        hasLeft = true
    }

    func finish() {
        pause()
        rover.send("L 0")
        rover.onReply = nil
    }

    private func received(_ reply: String) {
        waiting = max(0, waiting - 1)
        isBusy = reply == "busy"
        lastReply = .now
    }

    /// Copies the controller onto the same values the touch controls set, so every rule below applies to both.
    private func readGamepad() {
        guard let pad = gamepad.pad else {
            guard hasGamepad else { return }
            // It disconnected. Stop, and hand back to the joysticks on screen.
            hasGamepad = false
            steer = nil
            throttle = nil
            if wasPadHorn { isHornHeld = false }
            wasPadHorn = false
            heldButtons = []
            if isPadTurningCamera { pan = 0 }
            isPadTurningCamera = false
            return
        }
        hasGamepad = true

        let steer = stick(pad.leftThumbstick.xAxis.value)
        if steer != self.steer { self.steer = steer }
        let forward = stick(pad.rightTrigger.value)
        let reverse = stick(pad.leftTrigger.value)
        // Both together stop the rover but still count as held.
        let throttle = forward != nil && reverse != nil ? 0 : forward ?? reverse.map { -$0 }
        if throttle != self.throttle { self.throttle = throttle }

        let horn = pad.buttonA.isPressed
        if horn != wasPadHorn {
            wasPadHorn = horn
            isHornHeld = horn
        }
        if isNewPress(pad.buttonB), canUseLight { isLightOn.toggle() }
        if isNewPress(pad.buttonX) { speed = speed.next }
        if isNewPress(pad.buttonY) { takePhoto() }

        let look = stick(pad.rightThumbstick.xAxis.value)
        if look != nil || isPadTurningCamera, pan != look ?? 0 { pan = look ?? 0 }
        isPadTurningCamera = look != nil

        if isNewPress(pad.buttonMenu) { askToLeave() }
    }

    /// The same buttons mean yes and back while the question is open.
    private func readAnswer() {
        guard let pad = gamepad.pad else { return }
        let yes = isNewPress(pad.buttonA), back = isNewPress(pad.buttonB), menu = isNewPress(pad.buttonMenu)
        if back || menu { keepDriving() } else if yes { leave() }
    }

    /// True once for each press, however long it is held.
    private func isNewPress(_ button: GCControllerButtonInput) -> Bool {
        guard button.isPressed else {
            heldButtons.remove(ObjectIdentifier(button))
            return false
        }
        return heldButtons.insert(ObjectIdentifier(button)).inserted
    }

    /// A button held from before must not count as a press when its meaning changes.
    private func ignoreHeldButtons() {
        guard let pad = gamepad.pad else { return }
        for button in [pad.buttonA, pad.buttonB, pad.buttonX, pad.buttonY, pad.buttonMenu] { _ = isNewPress(button) }
    }

    private func takePhoto() {
        // An old picture is not what the rover sees now.
        guard video.isLive, let original = video.original else { return }
        photo?.cancel()
        if PhotoSaver.willAsk {
            isAskingForPhotos = true
            pause()
        }
        photo = Task {
            let result = await PhotoSaver.save(original)
            if isAskingForPhotos {
                isAskingForPhotos = false
                resume()
            }
            guard !Task.isCancelled else { return }
            photoNote = result
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { photoNote = nil }
        }
    }

    /// A stick or trigger never rests at exactly zero. Inside the dead zone it counts as released.
    private func stick(_ value: Float) -> Double? {
        let push = withDeadZone(Double(value), Joystick.deadZone)
        return push == 0 ? nil : push
    }

    private func step() {
        readGamepad()
        guard !isPaused else { return }  // the controller has just opened a question
        let now = ContinuousClock.now
        if !isHeld { isBlocked = false }
        if video.isLive, now - video.lastPicture > Self.videoLostAfter {
            video.markLost()
            if isHeld { isBlocked = true }
        }

        guard rover.status == .connected else {
            isLinked = false
            isHornDue = false
            show(.reconnecting)
            return
        }
        if !isLinked {
            isLinked = true
            isBusy = false
            waiting = 0
            lastReply = now
            nextLight = now
            isBlocked = isHeld
            // The last angle may have been lost with the old link.
            if hasTurnedCamera { panToSend = Int((pan * 60).rounded()) }
        }

        let silence = now - lastReply
        if silence > Self.reconnectAfter {
            rover.reconnect()
            isLinked = false
            show(.reconnecting)
            return
        }
        let isLate = silence > Self.lateAfter
        if isLate, isHeld { isBlocked = true }

        show(isBusy ? .busy : isLate ? .weak : isBlocked ? .letGo : video.isLive ? .ready : .noVideo)
        if !canDrive { isHornDue = false }

        if waiting < Self.maxWaiting {
            // The speed limits driving only, so slow can still turn sharply.
            let drive = isBlocked ? 0 : (throttle ?? 0) * Double(speed.rawValue)
            let turn = isBlocked ? 0 : (steer ?? 0) * 100
            send("D \(Int(drive.rounded())) \(Int(turn.rounded()))")
            isExtraTurn = true
        }
        if isExtraTurn { sendExtra() }
    }

    /// Sends the most urgent of the horn, light and camera. They have one place that driving cannot use, so a
    /// slow link never holds them back, and they take turns with driving, so they never hold that back either.
    private func sendExtra() {
        guard waiting <= Self.maxWaiting else { return }
        let now = ContinuousClock.now
        if canDrive, isHornDue || (isHornHeld && now >= nextHorn) {
            // Each command sounds the horn briefly, so it stops by itself if the link drops.
            send("H")
            isHornDue = false
            nextHorn = now + .milliseconds(150)
        } else if now >= nextLight {
            // Repeated so the headlight matches the button after the rover restarts.
            send("L \(isLightOn ? 1 : 0)")
            nextLight = now + .seconds(1)
        } else if state == .ready, let angle = panToSend {
            send("P \(angle)")
            hasTurnedCamera = true
            panToSend = nil
        } else {
            return
        }
        isExtraTurn = false
    }

    private func show(_ next: State) {
        guard state != next else { return }
        state = next
        guard let controller = gamepad.pad?.controller else { return }
        switch next {
        case .letGo, .reconnecting:
            rumble.play(.stopped, on: controller)
        case .weak where ContinuousClock.now >= nextWeakBuzz:
            // A link on the edge comes and goes, and must not buzz all the time.
            nextWeakBuzz = .now + .seconds(3)
            rumble.play(.weakLink, on: controller)
        default:
            break
        }
    }

    private func send(_ text: String) {
        if rover.send(text) { waiting += 1 }
    }
}
