import RealityKit
import SwiftUI

/// The rover on a turntable. Asleep, its camera looks around; awake, the headlight and wheels come on.
struct RoverStage: View {
    let rover: RoverModel
    let awake: Bool

    @State private var updates: EventSubscription?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(rover.stage)
            updates = content.subscribe(to: SceneEvents.Update.self) { event in
                rover.step(Float(event.deltaTime))
            }
        }
        .gesture(
            DragGesture()
                .onChanged { rover.turn(by: Float($0.translation.width)) }
                .onEnded { _ in rover.endTurn() }
        )
        .onChange(of: awake, initial: true) { rover.awake = awake }
        .onChange(of: reduceMotion, initial: true) { rover.still = reduceMotion }
        .accessibilityHidden(true)
    }
}
