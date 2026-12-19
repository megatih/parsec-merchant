// SPDX-License-Identifier: GPL-2.0-or-later
import Metal
import ParsecArt
import simd

/// The same units are used for every ship at a given camera distance. Local mesh units are converted to
/// metres at projection time. These are art dimensions, not statistics used by the game engine.
enum FleetScale {
    static func metresPerUnit(_ size: Int) -> Float {
        [3.2, 3.85, 4.8, 5.9, 7.24, 8][min(5, max(0, size))]
    }
}

struct FleetSocket: Decodable, Equatable {
    let name: String
    var origin: SIMD3<Float>
    var scale: SIMD3<Float>

    init(_ name: String, _ x: Float, _ y: Float, _ z: Float, _ scale: SIMD3<Float>) {
        self.name = name
        origin = SIMD3(x, y, z)
        self.scale = scale
    }
}

struct FleetMesh {
    struct Layout: Decodable {
        let sockets: [FleetSocket]
        let boxes: [[Float]]
    }

    let buffer: MTLBuffer
    let indexOffset: Int
    let count: Int
    let coarseCount: Int
    let sockets: [FleetSocket]
    let corners: [SIMD3<Float>]

    // PMF2 is little-endian. The header is followed by 24-byte vertices, UInt32 indices and JSON sockets.
    init?(device: MTLDevice, name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "fmesh"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe), (41...8_000_000).contains(data.count),
              data.prefix(4).elementsEqual("PMF2".utf8) else { return nil }
        let words = data.prefix(40).withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
        let vertices = Int(words[1])
        let count = Int(words[2])
        let coarse = Int(words[3])
        let offset = 40 + vertices * 24
        let end = offset + count * 4
        guard vertices > 0, coarse > 0, coarse <= count, coarse.isMultiple(of: 3), count.isMultiple(of: 3), end < data.count,
              let layout = try? JSONDecoder().decode(Layout.self, from: data[end...]),
              data[offset..<end].withUnsafeBytes({ $0.bindMemory(to: UInt32.self).allSatisfy { $0 < vertices } }),
              let buffer = data.withUnsafeBytes({ raw in
                  raw.baseAddress.flatMap { device.makeBuffer(bytes: $0, length: end) }
              }) else { return nil }
        self.buffer = buffer
        self.count = count
        indexOffset = offset
        coarseCount = coarse
        sockets = layout.sockets
        let boxes = layout.boxes.isEmpty ? [words.suffix(6).map(Float.init(bitPattern:))] : layout.boxes
        guard boxes.allSatisfy({ $0.count == 6 && $0.allSatisfy(\.isFinite) }) else { return nil }
        corners = boxes.flatMap { b in
            (0..<8).map { i in SIMD3(b[i & 1 == 0 ? 0 : 3], b[i & 2 == 0 ? 1 : 4], b[i & 4 == 0 ? 2 : 5]) }
        }
    }
}

/// The layout depends on the permanent spec. Cargo carried, damage, fuel remaining and installed items
/// are deliberately absent. The designer quote and the purchased customSpec therefore rebuild the same ship.
struct FleetPlan: Equatable {
    var body = SIMD3<Float>(repeating: 1)
    var sockets: [FleetSocket]

    init(stats: ShipArtStats) {
        let freight = 2 * Float(stats.cargoBays) / (60 + Float(stats.cargoBays))
        let passengers = Float(max(1, min(stats.crewQuarters, 5)) - 1)
        let fuel = Float(min(20, stats.fuelTanks)) / 20
        let armor = 1.35 * Float(stats.hullStrength) / (225 + Float(stats.hullStrength))
        let weapons = min(5, stats.weaponSlots)
        let shields = min(5, stats.shieldSlots)
        let gadgets = min(5, stats.gadgetSlots)
        let armed = Float(weapons) / 5
        let width = 0.72 + 0.52 * freight + passengers * 0.046 + 0.16 * armed
        let length = 0.86 + 0.32 * freight + 0.08 * fuel + 0.035 * Float(gadgets)
        let depth = 0.76 + 0.34 * armor + 0.29 * freight + 0.04 * Float(shields)
        body = SIMD3(length, width, depth)
        sockets = []
        let unit = 3.85 / FleetScale.metresPerUnit(stats.sizeClass)
        let cab = (0.63 + passengers * 0.049) * unit
        let roof = 0.67 * depth
        sockets.append(FleetSocket("Bridge", 1.79 * length, 0, roof * 0.86, SIMD3(repeating: cab)))
        sockets.append(FleetSocket("Radiator", -1.72 * length, 0, roof - 0.014, SIMD3(repeating: 0.67 + armor * 0.32)))
        let count = min(4, (stats.cargoBays + 17) / 18)
        for side: Float in [-1, 1] {
            let y = side * width
            if weapons > 0 {
                let span = (0.34 + armed * 1.68) / (1 + 0.48 * freight)
                // Root the swept heat exchanger in the lower keel, clear of side-loading freight doors.
                sockets.append(FleetSocket("Strake", -0.41 * length, 0.39 * y, -roof + 0.015,
                                           SIMD3(0.73 + armed * 0.28, side * span, -0.81 - armor * 0.29)))
            }
            if passengers > 0 {
                let scale = 0.53 + passengers * 0.127
                sockets.append(FleetSocket("Habitat", 0.73 * length, y * 0.68, roof - 0.038,
                                           SIMD3(scale, 0.63 + 0.08 * passengers, 0.88)))
            }
            let tank = SIMD3<Float>(0.56 + fuel * 0.73, 0.48 + 0.28 * fuel, 0.54 + 0.36 * fuel)
            sockets.append(FleetSocket("Reservoir", -0.68 * length, y * 0.76, roof * 0.68, tank))
            // Widen the thrust frame with the hold and overlap its roots with the aft bulkhead.
            sockets.append(FleetSocket("Plating", -1.98 * length, y * 0.74, 0, SIMD3(0.78, 1.4, 1.12)))
            let r = 0.32 + fuel * 0.12 + 0.09 * armed
            sockets.append(FleetSocket("Thruster", -2.35 * length, y * 0.96, 0, SIMD3(repeating: r)))
            if weapons >= 3 {
                sockets.append(FleetSocket("Thruster", -2.53 * length, y * 0.32, -0.205, SIMD3(repeating: 0.273)))
            }
            for j in 0..<count {
                let dx = length * 3.03 / Float(count)
                let x = -1.52 * length + dx * (Float(j) + 0.5)
                let radius = 0.47 + 0.47 * freight
                sockets.append(FleetSocket("Freight", x, side * (0.79 * width + 0.32 * radius), -0.076,
                                           SIMD3(min(1.37, dx / 1.34), radius, depth * 0.75)))
            }
            let bands = 1 + Int(armor * 4)
            for j in 0..<bands {
                let x = (1.05 - Float(j) * 0.59) * length
                sockets.append(FleetSocket("Plating", x, y * 0.59, roof * 0.81, SIMD3(0.51, 0.73, 0.56 + armor)))
            }
        }
        let firstMount = sockets.count
        // Five forward firing positions in a shallow arc, two staggered rails for electronics.
        for i in 0..<weapons {
            let lateral = Float(i) - 0.5 * Float(weapons - 1)
            let r = min(0.66, width * 1.8 / Float(weapons))
            let y = lateral * r * 0.81
            let x = 1.46 * length - abs(y) * 0.42
            sockets.append(FleetSocket("Weapon", x, y, -roof + 0.063 * abs(y), SIMD3(r, r, -r)))
        }
        for i in 0..<shields {
            let x = -0.96 * length + Float(i) * 0.455 * length
            sockets.append(FleetSocket("Shield", x, 0, roof, SIMD3(repeating: min(0.58, 0.53 * length))))
        }
        for i in 0..<gadgets {
            let x = -2.01 * length + Float(i) * 0.62 * length
            let r = min(0.61, 0.485 * length)
            sockets.append(FleetSocket("Gadget", x, 0, -roof, SIMD3(r, r, -r)))
        }
        // Show the actual rail layout even before any equipment has been fitted.
        let bases = sockets[firstMount...].map { slot in
            let p = slot.origin
            return FleetSocket("Socket", p.x, p.y, p.z, slot.scale)
        }
        sockets.insert(contentsOf: bases, at: firstMount)
    }

    init(sockets: [FleetSocket], input: ShipArtInput) {
        self.sockets = sockets
        guard input.kind.isBuyable else { return }
        // Different production runs use a narrow truss, a swept heat sink or a deeper reinforced frame.
        // Move the hardpoints with the skin, but keep the fittings the same physical size.
        let series = Int(((input.liverySeed ?? 0) / 27) % 3)
        body = [SIMD3(1.04, 0.89, 0.95), SIMD3(1, 1, 1), SIMD3(0.97, 1.14, 1.1)][series]
        for i in self.sockets.indices {
            self.sockets[i].origin *= body
            switch self.sockets[i].name {
            case "Outrigger":
                self.sockets[i].scale *= SIMD3<Float>(1.13, series == 1 ? 1.5 : 1, 1.1)
            case "Thruster":
                self.sockets[i].scale *= [0.95, 1, 1.12][series]
            default: break
            }
        }
        if series == 1 {
            let span: Float = input.kind == .flea ? 0.55 : 0.99
            let keel: Float = switch input.kind {
            case .beetle, .termite: -0.81
            case .bumblebee, .flea: -0.65
            default: -0.25
            }
            for side: Float in [-1, 1] {
                self.sockets.append(FleetSocket("Strake", -0.11, 0.43 * side, keel, SIMD3(0.79, span * side, -0.96)))
            }
        }
    }

    /// Resolve independent manufacturing options, then populate only the installed hardpoints.
    func parts(_ input: ShipArtInput) -> [FleetSocket] {
        let stats = input.stats
        let inventory = ["Weapon": stats.weapons ?? [], "Shield": stats.shields ?? [],
                         "Gadget": (stats.gadgets ?? []).filter { $0 != 6 }]
        let seed = input.liverySeed ?? 0
        var counters = [String: Int]()
        let style = input.kind == .custom ? UInt64(stats.crewQuarters + stats.weaponSlots * 3 + stats.fuelTanks * 9) : seed
        return sockets.compactMap { socket in
            let name = socket.name
            let index = counters[name, default: 0]
            counters[name] = index + 1
            let suffix: String
            if let items = inventory[name] {
                guard items.indices.contains(index) else { return nil }
                suffix = String(items[index])
            } else {
                switch name {
                case "Thruster": suffix = String(style % 3)
                case "Bridge": suffix = String((style / 3) % 3)
                case "Outrigger": suffix = String((style / 27) % 3)
                case "Radiator": suffix = String((style / 9) % 3)
                default: suffix = ""
                }
            }
            let p = socket.origin
            return FleetSocket(name + suffix, p.x, p.y, p.z, socket.scale)
        }
    }
}

struct FleetPart {
    let mesh: FleetMesh
    let socket: FleetSocket
}

struct FleetAssembly {
    let parts: [FleetPart]
    let shadow: MTLTexture
    let center: SIMD3<Float>
    let envelope: [SIMD3<Float>]

    init(parts: [FleetPart], shadow: MTLTexture) {
        self.shadow = shadow
        self.parts = parts
        let points = parts.flatMap { part in
            part.mesh.corners.map { part.socket.origin + $0 * part.socket.scale }
        }
        var lo = SIMD3<Float>(repeating: .infinity)
        var hi = -lo
        for point in points {
            lo = simd_min(lo, point)
            hi = simd_max(hi, point)
        }
        let mid = (hi + lo) / 2
        center = mid
        envelope = points.map { $0 - mid }
    }

    /// Project the bounds with the same perspective divide as the vertex shader. Including attached
    /// parts and subdivision of the wing boxes keeps the tips in view even at high pitch.
    func frame(yaw: Float, pitch: Float, aspect: Float, reference: Float) -> SIMD4<Float> {
        let eye = SIMD3(sin(yaw) * cos(pitch), -cos(yaw) * cos(pitch), sin(pitch))
        let right = SIMD3(cos(yaw), sin(yaw), 0)
        let up = cross(eye, right)
        var lo = SIMD2<Float>(repeating: .infinity)
        var hi = -lo
        for p in envelope {
            let screen = SIMD2(dot(p, right), dot(p, up)) / (1 - dot(p, eye) / 21)
            lo = simd_min(lo, screen)
            hi = simd_max(hi, screen)
        }
        let mid = (lo + hi) / 2
        let size = hi - lo
        let span = max(size.x / aspect, size.y, max(reference / aspect, reference * 0.55))
        return SIMD4(aspect, 1.84 / max(0.01, span), mid.x, mid.y)
    }
}
