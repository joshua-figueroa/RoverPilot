import SwiftUI

// Stands in for the drive screen until it is built.
struct DriveView: View {
    let leave: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Drive screen", systemImage: "steeringwheel")
        } description: {
            Text("Video and controls will go here.")
        } actions: {
            Button("Back", action: leave)
                .buttonStyle(.glass)
                .controlSize(.large)
        }
        .background(Color.ink)
        .preferredColorScheme(.dark)
    }
}
