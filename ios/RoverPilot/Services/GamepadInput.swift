import GameController
import Observation

/// Watches for a game controller with two sticks. iOS pairs it in Settings and tells the app when it is there.
@Observable
final class GamepadInput {
    /// The controller in use, or nil when none is connected.
    private(set) var pad: GCExtendedGamepad?
    var isConnected: Bool { pad != nil }

    init() {
        for name in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect, .GCControllerDidBecomeCurrent] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        refresh()
    }

    private func refresh() {
        let next = GCController.current?.extendedGamepad ?? GCController.controllers().lazy.compactMap(\.extendedGamepad).first
        if next !== pad { pad = next }
    }
}
