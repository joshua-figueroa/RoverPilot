import RealityKit
import UIKit
import simd

/// The rover's driver, sitting cross-legged like the 3D print on the real one. It faces +z.
final class Capybara {
    let root = Entity()

    /// It meditates with its eyes closed until the rover connects.
    var isAwake = false {
        didSet {
            openEyes.isEnabled = isAwake
            closedEyes.isEnabled = !isAwake
        }
    }

    private let figure = Entity()
    private let openEyes = Entity()
    private let closedEyes = Entity()

    init() {
        let fur = plain(0.70, 0.47, 0.32, roughness: 0.55)
        let dark = plain(0.10, 0.06, 0.05, roughness: 0.25)
        figure.addChild(ModelEntity(mesh: Self.sculpt(), materials: [fur]))

        for side: Float in [-1, 1] {
            let eye = ModelEntity(mesh: .generateSphere(radius: 0.0155), materials: [dark])
            eye.position = [side * 0.086, 0.563, 0.085]
            openEyes.addChild(eye)
            let glint = ModelEntity(mesh: .generateSphere(radius: 0.005), materials: [UnlitMaterial(color: .white)])
            glint.position = [side * 0.097, 0.571, 0.094]
            openEyes.addChild(glint)

            let lid = ModelEntity(mesh: .generateBox(width: 0.010, height: 0.009, depth: 0.042, cornerRadius: 0.004), materials: [dark])
            lid.position = [side * 0.095, 0.558, 0.082]
            closedEyes.addChild(lid)

            let ear = ModelEntity(mesh: .generateSphere(radius: 0.024), materials: [fur])
            ear.scale = [0.95, 1.15, 0.6]
            ear.position = [side * 0.066, 0.606, -0.040]
            figure.addChild(ear)

            let nostril = ModelEntity(mesh: .generateSphere(radius: 0.010), materials: [dark])
            nostril.scale = [0.8, 1.2, 0.6]
            nostril.position = [side * 0.028, 0.538, 0.247]
            figure.addChild(nostril)
        }
        figure.addChild(openEyes)
        figure.addChild(closedEyes)
        openEyes.isEnabled = false
        root.addChild(figure)
    }

    /// `amount` runs from -1 to 1.
    func breathe(_ amount: Float) {
        figure.scale = [1 + amount * 0.008, 1 + amount * 0.012, 1 + amount * 0.012]
    }

    // MARK: Sculpting

    /// Distance to the body's surface, negative inside. Rounded parts melt into each other like clay.
    private static func distance(_ point: SIMD3<Float>) -> Float {
        let p = SIMD3(abs(point.x), point.y, point.z)  // both sides are the same

        func ball(_ centre: SIMD3<Float>, _ radii: SIMD3<Float>) -> Float {
            let q = p - centre
            let a = simd_length(q / radii), b = simd_length(q / (radii * radii))
            return b == 0 ? -radii.min() : a * (a - 1) / b
        }
        func limb(_ from: SIMD3<Float>, _ to: SIMD3<Float>, _ radius: Float) -> Float {
            let along = to - from
            let t = simd_clamp(simd_dot(p - from, along) / simd_length_squared(along), 0, 1)
            return simd_distance(p, from + along * t) - radius
        }
        func block(_ centre: SIMD3<Float>, _ half: SIMD3<Float>, _ round: Float) -> Float {
            let q = simd_abs(p - centre) - half
            return simd_length(simd_max(q, .zero)) + min(q.max(), 0) - round
        }
        func blend(_ a: Float, _ b: Float, _ softness: Float) -> Float {
            let h = max(softness - abs(a - b), 0) / softness
            return min(a, b) - h * h * softness / 4
        }

        var d = ball([0, 0.20, -0.03], [0.160, 0.215, 0.150])                       // belly
        d = blend(d, ball([0, 0.09, -0.04], [0.185, 0.105, 0.165]), 0.06)           // hips
        d = blend(d, ball([0, 0.37, -0.01], [0.122, 0.150, 0.120]), 0.08)           // chest and neck
        d = blend(d, block([0, 0.522, 0.030], [0.044, 0.030, 0.070], 0.052), 0.06)  // head
        d = blend(d, block([0, 0.498, 0.160], [0.032, 0.034, 0.052], 0.040), 0.05)  // long square muzzle
        d = blend(d, limb([0.10, 0.07, 0.00], [0.205, 0.060, 0.12], 0.062), 0.04)   // thighs
        d = blend(d, limb([0.205, 0.050, 0.13], [0.035, 0.042, 0.215], 0.040), 0.02)  // crossed shins
        d = blend(d, limb([0.125, 0.335, 0.00], [0.205, 0.215, 0.05], 0.037), 0.03) // arms
        d = blend(d, limb([0.205, 0.215, 0.05], [0.200, 0.130, 0.165], 0.030), 0.015)
        d = blend(d, ball([0.200, 0.130, 0.180], [0.034, 0.024, 0.036]), 0.012)     // paws
        return max(d, -point.y)                                                     // sits flat
    }

    /// Turns the distance function into a smooth mesh (surface nets).
    private static func sculpt() -> MeshResource {
        let cell: Float = 0.0155
        let low = SIMD3<Float>(-0.2945, -0.022, -0.235)
        let count = SIMD3<Int>(38, 45, 34)
        let span = count &+ 1
        func index(_ x: Int, _ y: Int, _ z: Int) -> Int { x + span.x * (y + span.y * z) }
        func place(_ x: Int, _ y: Int, _ z: Int) -> SIMD3<Float> { low + cell * SIMD3(Float(x), Float(y), Float(z)) }

        var field = [Float](repeating: 0, count: span.x * span.y * span.z)
        for z in 0..<span.z {
            for y in 0..<span.y {
                for x in 0...count.x / 2 {  // the other half is a mirror image
                    let value = distance(place(x, y, z))
                    field[index(x, y, z)] = value
                    field[index(count.x - x, y, z)] = value
                }
            }
        }

        // One point in each cell the surface passes through.
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = []
        var pointIn = [UInt32?](repeating: nil, count: field.count)
        let corners = (0..<8).map { ($0 & 1, $0 >> 1 & 1, $0 >> 2 & 1) }
        let edges = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]
        for z in 0..<count.z {
            for y in 0..<count.y {
                for x in 0..<count.x {
                    guard abs(field[index(x, y, z)]) < cell * 4 else { continue }  // nowhere near the surface
                    let values = corners.map { field[index(x + $0.0, y + $0.1, z + $0.2)] }
                    guard values.contains(where: { $0 < 0 }), values.contains(where: { $0 >= 0 }) else { continue }
                    var sum = SIMD3<Float>.zero, hits: Float = 0
                    for (a, b) in edges where (values[a] < 0) != (values[b] < 0) {
                        let from = place(x + corners[a].0, y + corners[a].1, z + corners[a].2)
                        let to = place(x + corners[b].0, y + corners[b].1, z + corners[b].2)
                        sum += from + (to - from) * values[a] / (values[a] - values[b])
                        hits += 1
                    }
                    var point = sum / hits
                    let normal = slope(at: point)
                    point -= normal * distance(point)
                    pointIn[index(x, y, z)] = UInt32(positions.count)
                    positions.append(point)
                    normals.append(normal)
                }
            }
        }

        // Join the four cells around each grid edge the surface crosses.
        var triangles: [UInt32] = []
        for z in 1..<count.z {
            for y in 1..<count.y {
                for x in 1..<count.x {
                    let inside = field[index(x, y, z)] < 0
                    let around: [(Int, [Int])] = [
                        (index(x + 1, y, z), [index(x, y - 1, z - 1), index(x, y, z - 1), index(x, y, z), index(x, y - 1, z)]),
                        (index(x, y + 1, z), [index(x - 1, y, z - 1), index(x - 1, y, z), index(x, y, z), index(x, y, z - 1)]),
                        (index(x, y, z + 1), [index(x - 1, y - 1, z), index(x, y - 1, z), index(x, y, z), index(x - 1, y, z)]),
                    ]
                    for (next, cells) in around where (field[next] < 0) != inside {
                        let q = cells.compactMap { pointIn[$0] }
                        guard q.count == 4 else { continue }
                        triangles += inside ? [q[0], q[1], q[2], q[0], q[2], q[3]] : [q[0], q[2], q[1], q[0], q[3], q[2]]
                    }
                }
            }
        }

        var shape = MeshDescriptor()
        shape.positions = MeshBuffer(positions)
        shape.normals = MeshBuffer(normals)
        shape.primitives = .triangles(triangles)
        return try! MeshResource.generate(from: [shape])
    }

    private static func slope(at p: SIMD3<Float>) -> SIMD3<Float> {
        let e: Float = 0.002
        return simd_normalize(SIMD3(
            distance(p + [e, 0, 0]) - distance(p - [e, 0, 0]),
            distance(p + [0, e, 0]) - distance(p - [0, e, 0]),
            distance(p + [0, 0, e]) - distance(p - [0, 0, e])
        ))
    }
}
