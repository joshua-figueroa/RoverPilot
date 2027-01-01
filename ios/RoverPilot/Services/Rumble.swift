import CoreHaptics
import GameController

/// Vibrates the game controller, if it can. Starting its motors can take a moment, so that happens away from
/// the main thread, where it can never hold up a drive command.
nonisolated final class Rumble: @unchecked Sendable {
    enum Buzz {
        case weakLink, stopped

        /// Start and length in seconds, and strength from 0 to 1.
        var pulses: [(start: Double, length: Double, strength: Float)] {
            switch self {
            case .weakLink: [(0, 0.2, 0.5)]
            case .stopped: [(0, 0.2, 1), (0.32, 0.3, 1)]
            }
        }
    }

    // Everything below is only touched on this queue.
    private let queue = DispatchQueue(label: "rumble")
    private var engine: CHHapticEngine?
    private weak var owner: GCController?

    func play(_ buzz: Buzz, on controller: GCController) {
        nonisolated(unsafe) let controller = controller
        queue.async { [self] in
            if owner !== controller {
                engine = controller.haptics?.createEngine(withLocality: .default)
                owner = controller
            }
            guard let engine else { return }
            do {
                try engine.start()
                try engine.makePlayer(with: Self.pattern(buzz)).start(atTime: CHHapticTimeImmediate)
            } catch {
                owner = nil  // build a fresh engine next time
            }
        }
    }

    static func pattern(_ buzz: Buzz) throws -> CHHapticPattern {
        let events = buzz.pulses.map { pulse in
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: pulse.strength)],
                relativeTime: pulse.start, duration: pulse.length
            )
        }
        return try CHHapticPattern(events: events, parameters: [])
    }
}
