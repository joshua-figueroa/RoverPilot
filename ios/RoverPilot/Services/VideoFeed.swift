import Foundation
import ImageIO
import Observation

/// Shows the camera one picture at a time, so a slow link never builds up a delay.
@Observable
final class VideoFeed {
    private(set) var picture: CGImage?
    /// The same picture as the camera sent it, for saving.
    @ObservationIgnored private(set) var original: Data?
    private(set) var isLive = false
    @ObservationIgnored private(set) var lastPicture = ContinuousClock.now

    // A lost packet can stall a picture for over a second, so give up early and ask again.
    @ObservationIgnored private var patience = shortest
    private static let shortest = Duration.milliseconds(400)
    private static let longest = Duration.milliseconds(1500)

    private enum Answer {
        case picture(Data), late, failed
    }

    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.allowsCellularAccess = false  // the rover has no internet, so iOS may prefer mobile data
        settings.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        settings.urlCache = nil
        return URLSession(configuration: settings)
    }()

    func run() async {
        var coming: Task<Answer, Never>?
        while !Task.isCancelled {
            let request = coming ?? Task { await ask() }
            coming = nil
            switch await request.value {
            case .late:
                continue
            case .failed:
                try? await Task.sleep(for: .milliseconds(500))
            case .picture(let data):
                // Ask for the next picture while this one is being decoded.
                coming = Task { await ask() }
                guard let next = await Self.decode(data), !Task.isCancelled else { continue }
                picture = next
                original = data
                lastPicture = .now
                isLive = true
            }
        }
        coming?.cancel()
        isLive = false
    }

    func markLost() {
        isLive = false
    }

    private func ask() async -> Answer {
        let asked = ContinuousClock.now
        let load = Task { try await Self.session.data(from: RoverAddress.picture) }
        let limit = patience
        let timer = Task {
            try await Task.sleep(for: limit)
            load.cancel()
        }
        defer { timer.cancel() }
        do {
            let (data, response) = try await load.value
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return .failed }
            patience = min(Self.longest, max(Self.shortest, (ContinuousClock.now - asked) * 3))
            return .picture(data)
        } catch {
            guard load.isCancelled else { return .failed }
            patience = min(Self.longest, patience * 2)
            return .late
        }
    }

    @concurrent private static func decode(_ data: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
