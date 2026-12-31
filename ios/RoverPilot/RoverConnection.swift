import Foundation
import Network
import Observation

/// Keeps a link open to the rover's command socket so the app knows whether it can drive.
/// It only sends pings, which never take control of the rover or move it.
@Observable
final class RoverConnection {
    enum Status {
        case searching, noWiFi, notFound, localNetworkOff, connected
    }

    private(set) var status = Status.searching

    @ObservationIgnored private var search: Task<Void, Never>?
    @ObservationIgnored private var lastPong: ContinuousClock.Instant?
    @ObservationIgnored private let wifi = NWPathMonitor(requiredInterfaceType: .wifi)

    private static let connectTimeout = Duration.seconds(3)
    private static let pongTimeout = Duration.seconds(3)

    private static var address: URL {
        #if DEBUG
        // Launch with `-roverURL ws://localhost:8080/ws` to use a stand-in rover.
        if let text = UserDefaults.standard.string(forKey: "roverURL"), let url = URL(string: text) { return url }
        #endif
        return URL(string: "ws://192.168.4.1/ws")!
    }

    init() {
        wifi.start(queue: .main)
    }

    func start() {
        guard search == nil else { return }
        search = Task {
            while !Task.isCancelled {
                await visit()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func stop() {
        search?.cancel()
        search = nil
        status = .searching
    }

    /// Connects once and returns when the attempt fails or the link is lost.
    private func visit() async {
        let parameters = NWParameters.tcp
        // The rover has no internet, so iOS would otherwise prefer mobile data.
        parameters.prohibitedInterfaceTypes = [.cellular]
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)

        let link = NWConnection(to: .url(Self.address), using: parameters)
        link.start(queue: .main)
        defer { link.cancel() }

        let deadline = ContinuousClock.now + Self.connectTimeout
        while link.state != .ready {
            if case .failed = link.state { return lost(link) }
            if ContinuousClock.now > deadline { return lost(link) }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
        }

        // An open link is not enough: wait for the rover to answer.
        lastPong = nil
        let opened = ContinuousClock.now
        receive(on: link)
        while link.state == .ready, ContinuousClock.now - (lastPong ?? opened) < Self.pongTimeout {
            ping(link)
            try? await Task.sleep(for: lastPong == nil ? .milliseconds(200) : .seconds(1))
            if Task.isCancelled { return }
            if lastPong != nil, status != .connected { status = .connected }
        }
        lost(link)
    }

    private func lost(_ link: NWConnection) {
        if link.currentPath?.unsatisfiedReason == .localNetworkDenied {
            status = .localNetworkOff
        } else if wifi.currentPath.status != .satisfied {
            status = .noWiFi
        } else {
            status = .notFound
        }
    }

    private func ping(_ link: NWConnection) {
        let ping = NWProtocolWebSocket.Metadata(opcode: .ping)
        ping.setPongHandler(.main) { [weak self] error in
            guard error == nil else { return }
            MainActor.assumeIsolated { self?.lastPong = .now }
        }
        let context = NWConnection.ContentContext(identifier: "ping", metadata: [ping])
        link.send(content: Data("hi".utf8), contentContext: context, completion: .idempotent)
    }

    // Pongs and closes are only noticed while a receive is waiting.
    private func receive(on link: NWConnection) {
        link.receiveMessage { [weak self] _, _, _, error in
            MainActor.assumeIsolated {
                if error == nil { self?.receive(on: link) } else { link.cancel() }
            }
        }
    }
}
