import Foundation

/// The rover is always at the same address on its own Wi-Fi.
enum RoverAddress {
    static let commands = address("roverURL", "ws://192.168.4.1/ws")
    static let picture = address("videoURL", "http://192.168.4.1:81/frame")

    private static func address(_ override: String, _ real: String) -> URL {
        #if DEBUG
        // Launch with `-roverURL ws://… -videoURL http://…` to use a stand-in rover.
        if let text = UserDefaults.standard.string(forKey: override), let url = URL(string: text) { return url }
        #endif
        return URL(string: real)!
    }
}
