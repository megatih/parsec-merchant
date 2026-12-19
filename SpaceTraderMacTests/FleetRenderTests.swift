// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit
import Metal
import ParsecArt
import XCTest
@testable import ParsecMerchant

@MainActor
final class FleetRenderTests: XCTestCase {
    // Capture the real Metal pipeline so an accidental fallback or missing indexed draw can't pass as a good model.
    private func render(_ poses: [FlightHull], columns: Int, width: Int, height: Int, name: String?) throws -> Double {
        let renderer = try XCTUnwrap(HullRenderer.shared)
        let w = width * columns
        let h = height * ((poses.count + columns - 1) / columns)
        let target = try XCTUnwrap(FleetTarget(renderer: renderer, width: w, height: h))
        let pass = target.pass
        let output = target.output
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0.006, 0.011, 0.018, 0)
        let command = try XCTUnwrap(renderer.queue.makeCommandBuffer())
        let encoder = try XCTUnwrap(command.makeRenderCommandEncoder(descriptor: pass))
        for (i, pose) in poses.enumerated() {
            let x = (i % columns) * width
            let y = (i / columns) * height
            encoder.setViewport(MTLViewport(originX: Double(x), originY: Double(y), width: Double(width), height: Double(height), znear: 0, zfar: 1))
            encoder.setScissorRect(MTLScissorRect(x: x, y: y, width: width, height: height))
            let model = try XCTUnwrap(renderer.assembly(for: pose.input))
            renderer.encode(model, parameters: pose.parameters, size: CGSize(width: width, height: height), encoder: encoder)
        }
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        XCTAssertNil(command.error)
        if let name {
            var pixels = [UInt32](repeating: 0, count: w * h)
            output.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            for i in poses.indices {
                var hits = 0
                var border = 0
                for y in 0..<height {
                    let start = (i / columns * height + y) * w + (i % columns * width)
                    for x in 0..<width where pixels[start + x] >> 24 != 0 {
                        hits += 1
                        if x == 0 || y == 0 || x == width - 1 || y == height - 1 { border += 1 }
                    }
                }
                XCTAssertGreaterThan(hits, width * height / 200, "Empty model at \(i)")
                XCTAssertEqual(border, 0, "Fit clipped model at \(i)")
            }
            let data = pixels.withUnsafeBytes { Data($0) }
            let provider = try XCTUnwrap(CGDataProvider(data: data as CFData))
            let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
            let shot = try XCTUnwrap(CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: format),
                                             provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
            let attachment = XCTAttachment(image: NSImage(cgImage: shot, size: .zero))
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return (command.gpuEndTime - command.gpuStartTime) * 1000
    }

    private func fitted(_ kind: ShipArtKind, seed: UInt64) -> ShipArtInput {
        var ship = ShipArtInput(kind: kind)
        ship.liverySeed = seed
        ship.stats.weapons = Array([1, 2, 5, 0, 3].prefix(ship.stats.weaponSlots))
        ship.stats.shields = Array([1, 2, 0, 2, 1].prefix(ship.stats.shieldSlots))
        ship.stats.gadgets = Array([2, 0, 3, 4, 1].prefix(ship.stats.gadgetSlots))
        return ship
    }

    func testFleet() throws {
        let fleet = ShipArtKind.allCases.map { FlightHull(input: fitted($0, seed: UInt64(29 * $0.rawValue + 3))) }
        _ = try render(fleet, columns: 3, width: 660, height: 340, name: "Fleet")
        let turns = [ShipArtKind.gnat, .wasp, .custom].flatMap { kind in
            [0, 1, 2].map { i in
                FlightHull(input: fitted(kind, seed: 40 * UInt64(i)), yaw: [0.47, -0.94, 0.81][i], pitch: [0.26, 0.36, -0.61][i])
            }
        }
        _ = try render(turns, columns: 3, width: 800, height: 440, name: "Detail")
        let variants = [ShipArtKind.gnat, .hornet].flatMap { kind in
            [0, 40, 80].map { seed in FlightHull(input: fitted(kind, seed: UInt64(seed)), yaw: 0.74, pitch: 0.41) }
        }
        let designs = [(1, 8, 3, 1), (3, 40, 1, 3), (4, 92, 0, 5)].map { size, bays, weapons, crew in
            var ship = fitted(.custom, seed: 67)
            ship.stats.sizeClass = size
            ship.stats.cargoBays = bays
            ship.stats.weaponSlots = weapons
            ship.stats.weapons = Array([2, 1, 0].prefix(weapons))
            ship.stats.crewQuarters = crew
            return FlightHull(input: ship, yaw: 0.71, pitch: 0.43)
        }
        _ = try render(variants + designs, columns: 3, width: 780, height: 430, name: "Variants")
    }

    func testRotationCost() throws {
        var solo = [Double]()
        var pair = [Double]()
        for i in 0..<11 {
            let yaw = Double(i) * 0.53
            let left = FlightHull(input: fitted(.termite, seed: 9), yaw: yaw)
            let right = FlightHull(input: fitted(.wasp, seed: 14), yaw: -yaw)
            solo.append(try render([left], columns: 1, width: 1280, height: 720, name: nil))
            pair.append(try render([left, right], columns: 2, width: 840, height: 480, name: nil))
        }
        print("GPU median in ms. Rotating Termite \(solo.sorted()[5]), pair \(pair.sorted()[5])")
    }
}
