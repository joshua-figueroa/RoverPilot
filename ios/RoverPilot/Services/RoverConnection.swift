import Foundation
import Network
import Observation

/// Keeps a link open to the rover's command socket so the app knows whether it can drive.
/// By itself it only sends pings, which never take control of the rover or move it.
@Observable
final class RoverConnection {
    enum Status {
        case searching, noWiFi, notFound, localNetworkOff, connected
    }

    private(set) var status = Status.searching
    @ObservationIgnored var onReply: ((String) -> Void)?

    @ObservationIgnored private var search: Task<Void, Never>?
    @ObservationIgnored private var link: NWConnection?
    @ObservationIgnored private var lastHeard: ContinuousClock.Instant?
    @ObservationIgnored private let wifi = NWPathMonitor(requiredInterfaceType: .wifi)

    private static let connectTimeout = Duration.seconds(3)
    private static let silenceTimeout = Duration.seconds(3)

    init() {
        wifi.start(queue: .main)
    }

    func start() {
        guard search == nil else { return }
        search = Task {
            while !Task.isCancelled {
                await visit()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    func stop() {
        search?.cancel()
        search = nil
        status = .searching
    }

    /// Returns false when there is no link to send it on.
    @discardableResult
    func send(_ text: String) -> Bool {
        guard status == .connected, let link, link.state == .ready else { return false }
        let context = NWConnection.ContentContext(identifier: "command", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        link.send(content: Data(text.utf8), contentContext: context, completion: .idempotent)
        return true
    }

    /// Drops the current link and starts a fresh one.
    func reconnect() {
        link?.cancel()
    }

    /// Connects once and returns when the attempt fails or the link is lost.
    private func visit() async {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true  // send each small command at once
        let parameters = NWParameters(tls: nil, tcp: tcp)
        // The rover has no internet, so iOS would otherwise prefer mobile data.
        parameters.prohibitedInterfaceTypes = [.cellular]
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)

        let link = NWConnection(to: .url(RoverAddress.commands), using: parameters)
        link.start(queue: .main)
        self.link = link
        defer { link.cancel() }

        let deadline = ContinuousClock.now + Self.connectTimeout
        while link.state != .ready {
            // Waiting means this attempt was turned away. A fresh one gets through sooner.
            switch link.state {
            case .failed, .waiting: return lost(link)
            default: break
            }
            if ContinuousClock.now > deadline { return lost(link) }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
        }

        // An open link is not enough: wait for the rover to answer.
        lastHeard = nil
        let opened = ContinuousClock.now
        var nextPing = opened
        receive(on: link)
        while link.state == .ready, ContinuousClock.now - (lastHeard ?? opened) < Self.silenceTimeout {
            if ContinuousClock.now >= nextPing {
                ping(link)
                nextPing = .now + .seconds(1)
            }
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
            if lastHeard != nil, status != .connected { status = .connected }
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
            MainActor.assumeIsolated { self?.lastHeard = .now }
        }
        let context = NWConnection.ContentContext(identifier: "ping", metadata: [ping])
        link.send(content: Data("hi".utf8), contentContext: context, completion: .idempotent)
    }

    // Pongs and closes are only noticed while a receive is waiting.
    private func receive(on link: NWConnection) {
        link.receiveMessage { [weak self] data, context, _, error in
            MainActor.assumeIsolated {
                guard error == nil, let self else { return link.cancel() }
                // Pongs arrive here too, but only text answers a command.
                let message = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
                if let data, message?.opcode == .text, link === self.link {
                    self.lastHeard = .now
                    self.onReply?(String(decoding: data, as: UTF8.self))
                }
                self.receive(on: link)
            }
        }
    }
}
