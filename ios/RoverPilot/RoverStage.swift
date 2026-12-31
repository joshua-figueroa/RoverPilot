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

/// Built from simple shapes to match the real rover: two decks, four gear motor wheels, a Mega and a camera on a servo.
final class RoverModel {
    let stage = Entity()
    var awake = false
    var still = false
    var isShown = true {
        didSet { stage.isEnabled = isShown }
    }

    private let body = Entity()
    private let head = Entity()
    private var wheels: [Entity] = []
    private let sun = DirectionalLight()
    private let beam = SpotLight()
    private var lamp = ModelEntity()

    private var clock: Float = 0
    private var power: Float = 0
    private var spin: Float = 0
    private var yaw: Float = 0.6
    private var dragStart: Float?

    init() {
        let tyre = material(0.10, 0.11, 0.12, roughness: 0.9)
        let rim = material(1.00, 0.74, 0.20, roughness: 0.5)
        let deck = material(0.93, 0.95, 0.95, roughness: 0.35)
        let board = material(0.05, 0.47, 0.52, roughness: 0.5)
        let part = material(0.13, 0.15, 0.17, roughness: 0.5)
        let metal = material(0.75, 0.78, 0.80, roughness: 0.3, metallic: true)

        func box(_ w: Float, _ h: Float, _ d: Float, at p: SIMD3<Float>, _ m: RealityKit.Material, round: Float = 0.02, in parent: Entity) {
            let model = ModelEntity(mesh: .generateBox(width: w, height: h, depth: d, cornerRadius: round), materials: [m])
            model.position = p
            parent.addChild(model)
        }

        // Decks and electronics. The front faces +z.
        box(0.90, 0.05, 1.70, at: [0, 0.38, 0], deck, in: body)
        box(0.90, 0.05, 1.70, at: [0, 0.66, 0], deck, in: body)
        box(0.46, 0.20, 0.80, at: [0, 0.52, -0.10], part, in: body)
        for x: Float in [-0.38, 0.38] {
            for z: Float in [-0.75, 0.75] {
                box(0.05, 0.26, 0.05, at: [x, 0.52, z], metal, round: 0.01, in: body)
            }
        }
        box(0.54, 0.04, 0.98, at: [0, 0.73, -0.26], board, in: body)
        box(0.50, 0.04, 0.62, at: [0, 0.84, -0.18], board, in: body)
        box(0.09, 0.10, 0.60, at: [-0.22, 0.78, -0.18], part, in: body)
        box(0.09, 0.10, 0.60, at: [0.22, 0.78, -0.18], part, in: body)
        box(0.12, 0.05, 0.24, at: [-0.10, 0.88, -0.20], part, in: body)
        box(0.12, 0.05, 0.24, at: [0.10, 0.88, -0.20], part, in: body)
        box(0.18, 0.12, 0.18, at: [0.12, 0.80, -0.68], metal, in: body)

        // Wheels.
        for x: Float in [-0.62, 0.62] {
            for z: Float in [-0.52, 0.52] {
                let wheel = Entity()
                wheel.position = [x, 0.32, z]
                let rubber = ModelEntity(mesh: .generateCylinder(height: 0.24, radius: 0.32), materials: [tyre])
                let hub = ModelEntity(mesh: .generateCylinder(height: 0.26, radius: 0.21), materials: [rim])
                let cap = ModelEntity(mesh: .generateCylinder(height: 0.29, radius: 0.05), materials: [part])
                for shape in [rubber, hub, cap] {
                    shape.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
                    wheel.addChild(shape)
                }
                for i in 0..<3 {
                    let spoke = ModelEntity(mesh: .generateBox(width: 0.27, height: 0.05, depth: 0.38, cornerRadius: 0.01), materials: [part])
                    spoke.orientation = simd_quatf(angle: Float(i) * .pi / 3, axis: [1, 0, 0])
                    wheel.addChild(spoke)
                }
                body.addChild(wheel)
                wheels.append(wheel)
            }
        }

        // Camera on its pan servo.
        box(0.24, 0.22, 0.20, at: [0, 0.79, 0.62], material(0.16, 0.38, 0.80, roughness: 0.4), in: body)
        head.position = [0, 0.90, 0.64]
        box(0.10, 0.10, 0.10, at: [0, 0.05, 0], deck, in: head)
        box(0.40, 0.50, 0.06, at: [0, 0.34, 0], part, in: head)
        box(0.20, 0.20, 0.08, at: [0, 0.40, 0.06], metal, in: head)
        let barrel = ModelEntity(mesh: .generateCylinder(height: 0.12, radius: 0.085), materials: [part])
        barrel.position = [0, 0.40, 0.14]
        barrel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        head.addChild(barrel)
        let glass = ModelEntity(mesh: .generateSphere(radius: 0.065), materials: [material(0.10, 0.20, 0.45, roughness: 0.05)])
        glass.position = [0, 0.40, 0.18]
        head.addChild(glass)
        lamp = ModelEntity(mesh: .generateSphere(radius: 0.05), materials: [UnlitMaterial(color: .darkGray)])
        lamp.position = [0.12, 0.18, 0.05]
        head.addChild(lamp)
        beam.light.innerAngleInDegrees = 18
        beam.light.outerAngleInDegrees = 42
        beam.light.attenuationRadius = 8
        beam.look(at: [0.12, -0.6, 2], from: [0.12, 0.18, 0.12], relativeTo: head)
        head.addChild(beam, preservingWorldTransform: false)
        body.addChild(head)
        stage.addChild(body)

        let table = ModelEntity(mesh: .generateCylinder(height: 0.12, radius: 1.35), materials: [material(0.22, 0.27, 0.32, roughness: 0.8)])
        table.position.y = -0.06
        stage.addChild(table)

        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 12, depthBias: 2)
        sun.look(at: .zero, from: [-2.5, 4, 3], relativeTo: nil)
        stage.addChild(sun)

        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewOrientation = .horizontal  // the turntable always fits the width
        camera.camera.fieldOfViewInDegrees = 28
        camera.look(at: [0, 0.48, 0], from: [0, 2.1, 5.6], relativeTo: nil)
        stage.addChild(camera)
        step(0)
    }

    func turn(by points: Float) {
        let start = dragStart ?? yaw
        dragStart = start
        yaw = start + points * 0.01
    }

    func endTurn() {
        dragStart = nil
    }

    func step(_ seconds: Float) {
        guard isShown else { return }
        clock += seconds
        let wasLit = power > 0.5
        power += ((awake ? 1 : 0) - power) * min(1, seconds * 5)
        let lit = power > 0.5
        if lit != wasLit {
            lamp.model?.materials = [UnlitMaterial(color: lit ? .white : .darkGray)]
            spin = lit && !still ? 14 : 0
        }

        // The wheels rev once on connecting, then roll to a stop.
        spin *= exp(-seconds * 1.6)
        for wheel in wheels {
            wheel.orientation = simd_quatf(angle: spin * seconds, axis: [1, 0, 0]) * wheel.orientation
        }
        body.position.y = still ? 0 : abs(sin(clock * 22)) * spin * 0.0025

        let look = still ? 0 : sin(clock * 0.9) * 0.8 * (1 - power)
        head.orientation = simd_quatf(angle: look, axis: [0, 1, 0])
        body.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])

        sun.light.intensity = 900 + 2600 * power
        beam.light.intensity = 30000 * power
    }
}

private func material(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, roughness: Float, metallic: Bool = false) -> SimpleMaterial {
    SimpleMaterial(color: UIColor(red: r, green: g, blue: b, alpha: 1), roughness: .float(roughness), isMetallic: metallic)
}
