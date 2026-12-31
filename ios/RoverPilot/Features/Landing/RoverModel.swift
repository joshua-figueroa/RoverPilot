import RealityKit
import SwiftUI

/// Built from simple shapes to match the real rover: a clear deck over a brown one, four gear motor wheels,
/// the Mega and motor shield in between, and a cockpit on top: the camera on its servo in the middle looking past the capybara in front of it. The front faces +z.
final class RoverModel {
    let stage = Entity()
    var awake = false
    var still = false
    var isShown = true {
        didSet { stage.isEnabled = isShown }
    }

    private let body = Entity()
    private let head = Entity()
    private let driver = Capybara()
    private var wheels: [Entity] = []
    private let sun = DirectionalLight()
    private let beam = SpotLight()

    private var clock: Float = 0
    private var power: Float = 0
    private var spin: Float = 0
    private var yaw: Float = 0.68  // far enough round to see the camera behind the capybara
    private var dragStart: Float?

    init() {
        addDecks()
        addElectronics()
        addWheels()
        addCamera()

        driver.root.position = [0, Self.topDeck + 0.018, 0.46]
        driver.root.scale = .init(repeating: 0.75)  // small enough for the camera to see over its head
        body.addChild(driver.root)
        body.scale = .init(repeating: 1.12)
        stage.addChild(body)

        let table = ModelEntity(mesh: .generateCylinder(height: 0.12, radius: 1.35), materials: [plain(0.22, 0.27, 0.32, roughness: 0.8)])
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

    // MARK: Motion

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

        driver.isAwake = lit
        driver.breathe(still ? 0 : sin(clock * 1.7))
        driver.root.position.y = Self.topDeck + 0.018 + (still ? 0 : abs(sin(clock * 11)) * spin * 0.005)

        sun.light.intensity = 900 + 2600 * power
        beam.light.intensity = 30000 * power
    }

    // MARK: Parts

    private static let lowDeck: Float = 0.27
    private static let topDeck: Float = 0.62

    private func addDecks() {
        let brown = plain(0.72, 0.45, 0.32, roughness: 0.8)
        let clear = glass(0.88, 0.94, 0.96, opacity: 0.22)
        let edge = glass(0.95, 0.99, 1.0, opacity: 0.75)

        for (height, sheet) in [(Self.lowDeck, brown as RealityKit.Material), (Self.topDeck, clear)] {
            let plate = extrude(Self.deckOutline.subtracting(Self.deckHoles), depth: 0.03, sheet)
            plate.position.y = height
            body.addChild(plate)
            // Cut edges catch the light, which is what makes clear plastic readable.
            let rims = [Self.deckOutline.strokedPath(StrokeStyle(lineWidth: 0.014)), Self.deckHoles.strokedPath(StrokeStyle(lineWidth: 0.009))]
                .map { extrude($0, depth: 0.034, edge) }
            for rim in rims {
                rim.position.y = height
                body.addChild(rim)
            }
            for part in height == Self.topDeck ? [plate] + rims : rims {
                part.components.set(DynamicLightShadowComponent(castsShadow: false))
            }
        }

        let brass = plain(0.42, 0.34, 0.25, roughness: 0.35, metallic: true)
        let steel = plain(0.75, 0.75, 0.75, roughness: 0.3, metallic: true)
        for x: Float in [-1, 1] {
            for (across, along) in [(0.42, 0.90), (0.49, 0), (0.42, -0.90)] as [(Float, Float)] {
                cylinder(0.022, Self.topDeck - Self.lowDeck, at: [x * across, (Self.topDeck + Self.lowDeck) / 2, along], brass)
                cylinder(0.030, 0.02, at: [x * across, Self.topDeck + 0.022, along], steel)
            }
        }
    }

    // Seen from above: rounded bumpers at both ends, cut-outs for the wheels and a tab between them.
    private static let deckOutline = Path { path in
        // The bumpers are drawn as short straight lines, because extruding a real curve leaves gaps in its edge.
        func bumper(_ end: Double) -> [CGPoint] {
            (0...28).map { i in
                let t = Double(i) / 28, u = 1 - t
                let x = -0.56 * u * u * u - 0.36 * 3 * u * u * t + 0.36 * 3 * u * t * t + 0.56 * t * t * t
                return CGPoint(x: x * end, y: (0.86 + 0.32 * 3 * u * t) * end)
            }
        }
        path.addLines(bumper(1))
        for (x, y) in [(0.36, 0.86), (0.36, 0.19), (0.57, 0.19), (0.57, -0.19), (0.36, -0.19), (0.36, -0.86)] {
            path.addLine(to: CGPoint(x: x, y: y))
        }
        for point in bumper(-1) { path.addLine(to: point) }
        for (x, y) in [(-0.36, -0.86), (-0.36, -0.19), (-0.57, -0.19), (-0.57, 0.19), (-0.36, 0.19), (-0.36, 0.86)] {
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.closeSubpath()
    }

    private static let deckHoles = Path { path in
        path.addEllipse(in: CGRect(x: -0.09, y: -0.92, width: 0.18, height: 0.18))
        for side in [-1.0, 1.0] {
            path.addRoundedRect(in: CGRect(x: side * 0.22 - 0.05, y: 0.52, width: 0.10, height: 0.05), cornerSize: CGSize(width: 0.01, height: 0.01))
            path.addRoundedRect(in: CGRect(x: side * 0.24 - 0.02, y: -0.62, width: 0.04, height: 0.14), cornerSize: CGSize(width: 0.01, height: 0.01))
            path.addRoundedRect(in: CGRect(x: side * 0.44 - 0.07, y: 0.07, width: 0.14, height: 0.04), cornerSize: CGSize(width: 0.01, height: 0.01))
            path.addRoundedRect(in: CGRect(x: side * 0.24 - 0.09, y: 0.86, width: 0.18, height: 0.035), cornerSize: CGSize(width: 0.015, height: 0.015))
        }
    }

    private func addElectronics() {
        let mega = plain(0.05, 0.36, 0.50, roughness: 0.5)
        let shield = plain(0.08, 0.42, 0.62, roughness: 0.5)
        let chip = plain(0.10, 0.11, 0.12, roughness: 0.5)
        let white = plain(0.92, 0.92, 0.90, roughness: 0.6)
        let terminal = plain(0.12, 0.35, 0.85, roughness: 0.4)
        let floor = Self.lowDeck + 0.015

        box(0.42, 0.03, 0.80, at: [0, floor + 0.05, 0.02], mega)
        for x: Float in [-0.18, 0.18] { box(0.05, 0.08, 0.72, at: [x, floor + 0.10, 0.02], chip) }
        box(0.40, 0.03, 0.54, at: [0, floor + 0.15, 0.10], shield)
        for z: Float in [0.02, 0.22] { box(0.10, 0.04, 0.17, at: [0.02, floor + 0.185, z], chip) }
        for x: Float in [-0.16, 0.16] { box(0.06, 0.07, 0.28, at: [x, floor + 0.20, 0.10], terminal) }
        box(0.15, 0.12, 0.18, at: [0.10, floor + 0.11, -0.42], plain(0.75, 0.76, 0.78, roughness: 0.3, metallic: true))

        // Breadboard strips and the battery.
        box(0.64, 0.07, 0.10, at: [0, floor + 0.035, 0.66], white)
        box(0.10, 0.07, 0.56, at: [-0.27, floor + 0.035, -0.60], white)
        box(0.36, 0.16, 0.42, at: [0.08, floor + 0.08, -0.72], chip, round: 0.03)

        // The power light, as on the real board.
        let light = ModelEntity(mesh: .generateSphere(radius: 0.018), materials: [UnlitMaterial(color: UIColor(red: 0.3, green: 1, blue: 0.35, alpha: 1))])
        light.position = [0.19, floor + 0.19, 0.42]
        body.addChild(light)

        let orange = plain(0.95, 0.42, 0.12, roughness: 0.5), red = plain(0.80, 0.10, 0.10, roughness: 0.5)
        let cream = plain(0.93, 0.90, 0.84, roughness: 0.5)
        // The camera's wires loop back and down through the rear deck slots.
        wire([[0.04, 1.07, -0.13], [0.08, 1.12, -0.34], [0.25, 0.98, -0.52], [0.24, 0.52, -0.55]], orange)
        wire([[-0.04, 1.11, -0.13], [-0.06, 1.17, -0.34], [-0.25, 1.02, -0.52], [-0.24, 0.52, -0.55]], cream)
        wire([[-0.07, 1.08, -0.13], [-0.10, 1.12, -0.30], [-0.26, 0.96, -0.46], [-0.24, 0.52, -0.51]], cream)
        wire([[0.14, 0.50, -0.10], [0.28, 0.53, -0.32], [0.24, 0.50, -0.52], [0.16, 0.44, -0.60]], red)
        wire([[0.30, 0.34, 0.30], [0.30, 0.42, 0.40], [0.26, 0.48, 0.34], [0.18, 0.48, 0.22]], red)
    }

    private func addWheels() {
        let rubber = plain(0.085, 0.09, 0.10, roughness: 0.85)
        let yellow = plain(1.00, 0.70, 0.08, roughness: 0.45)
        let dark = plain(0.05, 0.05, 0.055, roughness: 0.9)
        let hole = Path(ellipseIn: CGRect(x: -0.215, y: -0.215, width: 0.43, height: 0.43))

        // Two rows of tread blocks, half a block apart.
        let treads = [0.0, 0.5].map { shift in
            Path { path in
                let blocks = 22
                for i in 0..<blocks {
                    for (part, radius) in [(0.0, 0.283), (0.12, 0.305), (0.68, 0.305), (0.80, 0.283)] {
                        let angle = (Double(i) + part + shift) / Double(blocks) * 2 * .pi
                        let point = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
                        if i == 0 && part == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                path.closeSubpath()
            }.subtracting(hole)
        }
        let rim = hole.subtracting(Path(ellipseIn: CGRect(x: -0.18, y: -0.18, width: 0.36, height: 0.36)))
        let spokes = Path { path in
            for i in 0..<5 {
                let spoke = Path { spoke in
                    spoke.addLines([CGPoint(x: -0.045, y: 0), CGPoint(x: -0.026, y: 0.19), CGPoint(x: 0.026, y: 0.19), CGPoint(x: 0.045, y: 0)])
                    spoke.closeSubpath()
                }
                path.addPath(spoke, transform: CGAffineTransform(rotationAngle: Double(i) * 2 * .pi / 5))
            }
        }
        let treadMeshes = treads.map { mesh($0, depth: 0.12) }
        let rimMesh = mesh(rim, depth: 0.25), spokeMesh = mesh(spokes, depth: 0.215)

        for side: Float in [-1, 1] {
            for z: Float in [-0.525, 0.525] {
                let wheel = Entity()
                wheel.position = [side * 0.52, 0.305, z]
                let turned = Entity()  // the parts are made facing +z, so turn them to face sideways
                turned.orientation = simd_quatf(angle: side * .pi / 2, axis: [0, 1, 0])
                wheel.addChild(turned)
                for (i, tread) in treadMeshes.enumerated() {
                    let row = ModelEntity(mesh: tread, materials: [rubber])
                    row.position.z = i == 0 ? -0.06 : 0.06
                    turned.addChild(row)
                }
                turned.addChild(ModelEntity(mesh: rimMesh, materials: [yellow]))
                turned.addChild(ModelEntity(mesh: spokeMesh, materials: [yellow]))
                let backing = ModelEntity(mesh: .generateCylinder(height: 0.12, radius: 0.20), materials: [dark])
                backing.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                turned.addChild(backing)
                let hub = ModelEntity(mesh: .generateCylinder(height: 0.24, radius: 0.055), materials: [yellow])
                hub.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                turned.addChild(hub)
                body.addChild(wheel)
                wheels.append(wheel)
                // Gear motor, tucked under the lower deck.
                box(0.14, 0.14, 0.44, at: [side * 0.30, 0.18, z * 0.86], yellow, round: 0.03)
            }
        }
    }

    private func addCamera() {
        let blue = plain(0.07, 0.22, 0.62, roughness: 0.35)
        let white = plain(0.95, 0.94, 0.90, roughness: 0.5)
        let board = plain(0.10, 0.11, 0.12, roughness: 0.5)
        let metal = plain(0.78, 0.80, 0.82, roughness: 0.3, metallic: true)
        let z: Float = -0.05, base = Self.topDeck + 0.015

        // Micro servo with its label.
        box(0.15, 0.22, 0.28, at: [0, base + 0.11, z - 0.01], blue)
        box(0.21, 0.02, 0.16, at: [0, base + 0.16, z], blue, round: 0.005)
        for side: Float in [-1, 1] {
            box(0.004, 0.13, 0.20, at: [side * 0.076, base + 0.09, z - 0.01], plain(0.09, 0.08, 0.07, roughness: 0.4), round: 0.001)
            box(0.005, 0.045, 0.16, at: [side * 0.077, base + 0.085, z - 0.01], plain(0.80, 0.66, 0.38, roughness: 0.4), round: 0.001)
        }

        head.position = [0, base + 0.22, z]
        let arm = extrude(Path { path in
            path.move(to: CGPoint(x: -0.27, y: 0.11))
            path.addQuadCurve(to: CGPoint(x: 0.27, y: 0.11), control: CGPoint(x: 0, y: 0.03))
            path.addLine(to: CGPoint(x: 0.25, y: 0.00))
            path.addQuadCurve(to: CGPoint(x: -0.25, y: 0.00), control: CGPoint(x: 0, y: -0.20))
            path.closeSubpath()
        }, depth: 0.045, white)
        arm.position.y = 0.022
        head.addChild(arm)

        // ESP32-CAM: lens at the top, pins at the back.
        box(0.09, 0.12, 0.08, at: [0, 0.10, -0.05], plain(0.75, 0.08, 0.12, roughness: 0.4), in: head)
        box(0.30, 0.44, 0.025, at: [0, 0.27, 0], board, round: 0.012, in: head)
        box(0.17, 0.13, 0.02, at: [0, 0.14, 0.02], metal, round: 0.005, in: head)
        box(0.12, 0.12, 0.05, at: [0, 0.38, 0.03], board, round: 0.01, in: head)
        for side: Float in [-1, 1] { box(0.035, 0.38, 0.07, at: [side * 0.125, 0.28, -0.045], board, round: 0.005, in: head) }
        let barrel = ModelEntity(mesh: .generateCylinder(height: 0.08, radius: 0.058), materials: [plain(0.05, 0.05, 0.06, roughness: 0.3)])
        barrel.position = [0, 0.38, 0.08]
        barrel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        head.addChild(barrel)
        let lens = ModelEntity(mesh: .generateSphere(radius: 0.044), materials: [plain(0.10, 0.20, 0.45, roughness: 0.05)])
        lens.position = [0, 0.38, 0.098]
        head.addChild(lens)

        beam.light.innerAngleInDegrees = 18
        beam.light.outerAngleInDegrees = 42
        beam.light.attenuationRadius = 8
        // Starts ahead of the capybara, or it would light up its back instead of the floor.
        beam.look(at: [0, -0.8, 2.3], from: [0, 0.23, 0.85], relativeTo: head)
        head.addChild(beam, preservingWorldTransform: false)
        body.addChild(head)
    }

    // MARK: Shapes

    private func box(_ w: Float, _ h: Float, _ d: Float, at position: SIMD3<Float>, _ material: RealityKit.Material, round: Float = 0.01, in parent: Entity? = nil) {
        let model = ModelEntity(mesh: .generateBox(width: w, height: h, depth: d, cornerRadius: round), materials: [material])
        model.position = position
        (parent ?? body).addChild(model)
    }

    private func cylinder(_ radius: Float, _ height: Float, at position: SIMD3<Float>, _ material: RealityKit.Material) {
        let model = ModelEntity(mesh: .generateCylinder(height: height, radius: radius), materials: [material])
        model.position = position
        body.addChild(model)
    }

    /// A flat shape drawn from above (x across, y towards the front).
    private func extrude(_ path: Path, depth: Float, _ material: RealityKit.Material) -> ModelEntity {
        // Laid down with its front side up, because the back of an extruded shape is lit wrongly.
        let flipped = path.applying(CGAffineTransform(scaleX: 1, y: -1))
        let model = ModelEntity(mesh: mesh(flipped, depth: depth), materials: [material])
        model.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        return model
    }

    private func mesh(_ path: Path, depth: Float) -> MeshResource {
        var options = MeshResource.ShapeExtrusionOptions()
        options.extrusionMethod = .linear(depth: depth)
        options.boundaryResolution = .uniformSegmentsPerSpan(segmentCount: 24)
        // Only fails for shapes with no area, and these are all fixed.
        return try! MeshResource(extruding: path, extrusionOptions: options)
    }

    /// A round wire through four curve points.
    private func wire(_ p: [SIMD3<Float>], _ material: RealityKit.Material) {
        let steps = 14
        let points = (0...steps).map { i -> SIMD3<Float> in
            let t = Float(i) / Float(steps), u = 1 - t
            let ends = u * u * u * p[0] + t * t * t * p[3]
            return ends + 3 * u * u * t * p[1] + 3 * u * t * t * p[2]
        }
        for (from, to) in zip(points, points.dropFirst()) {
            let piece = ModelEntity(mesh: .generateCylinder(height: simd_distance(from, to) + 0.008, radius: 0.011), materials: [material])
            piece.position = (from + to) / 2
            piece.orientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(to - from))
            body.addChild(piece)
        }
    }
}

func plain(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, roughness: Float, metallic: Bool = false) -> SimpleMaterial {
    SimpleMaterial(color: UIColor(red: r, green: g, blue: b, alpha: 1), roughness: .float(roughness), isMetallic: metallic)
}

private func glass(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, opacity: Float) -> PhysicallyBasedMaterial {
    var material = PhysicallyBasedMaterial()
    material.baseColor = .init(tint: UIColor(red: r, green: g, blue: b, alpha: 1))
    material.roughness = 0.12
    material.blending = .transparent(opacity: .init(floatLiteral: opacity))
    return material
}
