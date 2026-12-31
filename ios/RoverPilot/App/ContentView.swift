import SwiftUI

struct ContentView: View {
    @State private var rover = RoverConnection()
    @State private var model = RoverModel()
    @State private var gamepad = GamepadInput()
    @State private var driving = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            // Stays loaded behind the drive screen: a rebuilt RealityView can come back blank.
            LandingView(status: rover.status, model: model, gamepad: gamepad, isCovered: driving) { driving = true }
            if driving {
                DriveView(rover: rover, gamepad: gamepad) { driving = false }  // leaving the screen stops the rover
            }
        }
        .statusBarHidden()
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { rover.start() }
            if scenePhase == .background {
                driving = false
                rover.stop()
            }
        }
        .onChange(of: driving) { model.isShown = !driving }
        .task(id: rover.status) {
            // Ride out a short drop on the drive screen, then go back.
            guard rover.status != .connected, driving else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { driving = false }
        }
    }
}

#Preview(traits: .landscapeLeft) {
    ContentView()
}
