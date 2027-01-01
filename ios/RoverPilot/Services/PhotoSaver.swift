import Foundation
import Photos

/// Adds a camera picture to the phone's photo library. It may only add, never look at what is there.
nonisolated enum PhotoSaver {
    enum Result {
        case saved, notAllowed, failed
    }

    /// True when the next save makes iOS ask the user first.
    static var willAsk: Bool { PHPhotoLibrary.authorizationStatus(for: .addOnly) == .notDetermined }

    // Photos calls back on its own thread, so nothing here may belong to the main actor.
    @concurrent static func save(_ picture: Data) async -> Result {
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { return .notAllowed }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                // The picture as the camera sent it, so it is not squeezed a second time.
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: picture, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}
