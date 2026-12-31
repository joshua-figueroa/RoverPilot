import Foundation
import Observation

/// Turns the controls into commands. The timing and stop rules match the rover's own web page.
@Observable
final class DriveController {
    enum Speed: Int, CaseIterable {
        case slow = 40, mid = 70, fast = 100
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
    @ObservationIgnored private var isPaused = false
    @ObservationIgnored private var isLinked = false
    @ObservationIgnored private var isBusy = false
    /// Set when it is not safe to go on. Clears once both joysticks are released.
    @ObservationIgnored private var isBlocked = false
    /// Commands the rover has not answered. Limited, so old commands never pile up and move it late.
    @ObservationIgnored private var waiting = 0
    @ObservationIgnored private var lastReply = ContinuousClock.now
    @ObservationIgnored private var nextLight = ContinuousClock.now
    @ObservationIgnored private var nextHorn = ContinuousClock.now
    /// A press that has not been sent yet, so even a quick tap sounds.
    @ObservationIgnored private var isHornDue = false
    @ObservationIgnored private var isExtraTurn = true
    @ObservationIgnored private var panToSend: Int?

    private var isHeld: Bool { steer != nil || throttle != nil }

    init(rover: RoverConnection) {
        self.rover = rover
    }

    func run() async {
        rover.onReply = { [weak self] in self?.received($0) }
        async let feed: Void = video.run()
        while !Task.isCancelled {
            if !isPaused { step() }
            try? await Task.sleep(for: Self.sendEvery)
        }
        await feed
    }

    /// Stops the rover and sends nothing more until `resume`.
    func pause() {
        guard !isPaused else { return }
        isPaused = true
        isHornHeld = false
        isHornDue = false
        panToSend = nil
        rover.send("S")
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        isLinked = false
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

    private func step() {
        let now = ContinuousClock.now
        if !isHeld { isBlocked = false }
        if video.isLive, now - video.lastPicture > Self.videoLostAfter {
            video.markLost()
            if isHeld { isBlocked = true }
        }

        guard rover.status == .connected else {
            isLinked = false
            isHornDue = false
            panToSend = nil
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
        if state != .ready { panToSend = nil }

        if waiting < Self.maxWaiting {
            let limit = isBlocked ? 0 : Double(speed.rawValue)
            send("D \(Int(((throttle ?? 0) * limit).rounded())) \(Int(((steer ?? 0) * limit).rounded()))")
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
        } else if let angle = panToSend {
            send("P \(angle)")
            panToSend = nil
        } else {
            return
        }
        isExtraTurn = false
    }

    private func show(_ next: State) {
        if state != next { state = next }
    }

    private func send(_ text: String) {
        if rover.send(text) { waiting += 1 }
    }
}
