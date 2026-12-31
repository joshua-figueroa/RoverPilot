import SwiftUI

struct ContentView: View {
    @State private var rover = RoverConnection()
    @State private var model = RoverModel()
    @State private var driving = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            // Stays loaded behind the drive screen: a rebuilt RealityView can come back blank.
            LandingView(status: rover.status, model: model, isCovered: driving) { driving = true }
            if driving {
                DriveView { driving = false }
            }
        }
        .statusBarHidden()
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { rover.start() }
            if scenePhase == .background { rover.stop() }
        }
        .onChange(of: driving) { model.isShown = !driving }
        .onChange(of: rover.status) {
            if rover.status != .connected { driving = false }
        }
    }
}

#Preview(traits: .landscapeLeft) {
    ContentView()
}
