// SPDX-License-Identifier: GPL-2.0-or-later
import CoreGraphics
import Metal
import ParsecArt
import ParsecEngine
import ParsecPersistence
import simd
import Testing
@testable import ParsecMerchant

@MainActor
struct FlightTests {
    @Test("Every model loads and the real Metal shader compiles")
    func hulls() throws {
        let renderer = try #require(HullRenderer.shared)
        for kind in ShipArtKind.allCases {
            let assembly = try #require(renderer.assembly(for: ShipArtInput(kind: kind)))
            #expect(!assembly.parts.isEmpty)
            #expect(assembly.parts.allSatisfy { $0.mesh.count > 0 && $0.mesh.count.isMultiple(of: 3) })
        }
    }

    @Test("Every environment and portrait cell loads from the product, and identities are distinct")
    func art() throws {
        for item in FlightPlate.allCases {
            for n in 0..<(item.grid.columns * item.grid.rows) {
                let cell = try #require(item.image(n))
                #expect(cell.width >= 128 && cell.height >= 128)
            }
        }
        for seed in [UInt64(1), 11, 24, 292] {
            let state = try #require(try TestSessions.playing(seed: seed).state)
            var faces = (0..<CrewID.count).map { CrewPhoto(crewID: $0, state: state).index }
            faces += [PortraitRole.ahab, .conrad, .huie].map { CrewPhoto(role: $0).index }
            #expect(Set(faces).count == faces.count)
        }
    }

    @Test("External fittings follow slot order and never expose hidden bays")
    func fittings() throws {
        var ship = ShipArtInput(kind: .custom)
        ship.stats.weapons = [0, 2, 5]
        ship.stats.shields = [1, 0]
        ship.stats.gadgets = [4, 6, 1]
        ship.stats.weaponSlots = 5
        ship.stats.shieldSlots = 5
        ship.stats.gadgetSlots = 5
        let plan = FleetPlan(stats: ship.stats)
        let pose = plan.parts(ship)
        let names = pose.map(\.name)
        #expect(names.suffix(7) == ["Weapon0", "Weapon2", "Weapon5", "Shield1", "Shield0", "Gadget4", "Gadget1"])
        ship.stats.gadgets = [4, 1]
        #expect(plan.parts(ship) == pose)
        let renderer = try #require(HullRenderer.shared)
        for i in 0..<6 {
            ship.stats.weapons = [0, 1, 2, 3, i]
            ship.stats.shields = [0, 0, 1, 1, 2]
            ship.stats.gadgets = [0, 1, 2, 3, i]
            let assembly = try #require(renderer.assembly(for: ship))
            #expect(assembly.parts.count == pose.count + 9)
            #expect(assembly.parts.last?.socket.name == "Gadget\(i)")
        }
        ship.derelict = true
        #expect(FlightHull(input: ship).parameters[1].w == 0)
    }

    @Test("Grab rotation and mirrored rotation both follow the pointer without changing pitch")
    func orbitDirection() {
        for start in [0.54, 1.57, 3.14, 4.71] {
            let right = HullInspection.rotated(start, by: 71, facing: .right)
            let left = HullInspection.rotated(start, by: -71, facing: .right)
            #expect(right < start && left > start)
            #expect(abs(HullInspection.rotated(right, by: -71, facing: .right) - start) < 0.00001)
            #expect(HullInspection.rotated(start, by: 71, facing: .left) == left)
        }
    }

    @Test("The custom preview, purchased hull and restored save share a layout independent of repair, fuel and equipment")
    func customConstruction() throws {
        let session = try TestSessions.playing()
        try TestSessions.edit(session) { state in
            state.galaxy.systems[state.commander.currentSystem].shipyard = .kuat
            state.galaxy.systems[state.commander.currentSystem].techLevel = .hiTech
            state.commander.cash = 700_000
            state.commander.debt = 0
        }
        var draft = DesignerDraft(yard: .kuat, design: Designer.minimumDesign(size: .huge, yard: .kuat))
        draft.name = "Cargo Test"
        draft.increment(.weaponSlots)
        draft.increment(.shieldSlots)
        for _ in 0..<21 { draft.increment(.cargoBays) }
        let store = DesignTemplateStore(root: session.slotStore.root)
        try store.save(draft.design)
        let template = try #require(store.load().first { $0.name == draft.name })
        let quote = try #require(session.state?.designQuote(template))
        #expect(quote.canBuild)
        let design = ArtAdapters.designInput(quote.design, price: quote.spec.price)
        let plan = FleetPlan(stats: design.stats)
        session.send(.buildDesign(quote.design, transfers: []), acknowledging: [.buyShip])
        let state = try #require(session.state)
        #expect(state.commander.ship.type == .custom)
        let slot = SlotStore.newSlotID()
        try session.slotStore.save(state, slot: slot, gameID: slot)
        var restored = try session.slotStore.load(slot: slot).state
        let purchased = ArtAdapters.playerShipInput(restored)
        #expect(plan == FleetPlan(stats: purchased.stats))
        #expect(plan.parts(design) == plan.parts(purchased))
        restored.commander.ship.weapons = [.beamLaser]
        restored.commander.ship.hull -= 2
        restored.commander.ship.fuel -= 1
        let after = ArtAdapters.playerShipInput(restored)
        #expect(plan == FleetPlan(stats: after.stats))
        #expect(plan.parts(after).map(\.name).contains("Weapon1"))
        var changed = design.stats
        changed.cargoBays += 20
        #expect(plan != FleetPlan(stats: changed))
    }

    @Test("Structural variants stay consistent while the ship moves, with matched scale and room to rotate")
    func fit() throws {
        let renderer = try #require(HullRenderer.shared)
        var input = ShipArtInput(kind: .gnat)
        var versions = Set<[String]>()
        for code: UInt64 in [0, 13, 26, 35, 74] {
            input.liverySeed = code
            let build = try #require(renderer.assembly(for: input))
            versions.insert(build.parts.map { $0.socket.name })
            input.phase += 4
            let again = try #require(renderer.assembly(for: input))
            #expect(again.parts.map(\.socket) == build.parts.map(\.socket))
        }
        #expect(versions.count == 5)
        var worst: Float = 0
        for kind in ShipArtKind.allCases {
            let ship = try #require(renderer.assembly(for: ShipArtInput(kind: kind)))
            for pitch: Float in [-1.42, -0.52, 0.31, 1.42] {
                for i in 0..<12 {
                    let yaw = Float(i) * 0.524
                    let eye = SIMD3(sin(yaw) * cos(pitch), -cos(yaw) * cos(pitch), sin(pitch))
                    let right = SIMD3(cos(yaw), sin(yaw), 0)
                    let up = cross(eye, right)
                    let aspect: Float = i.isMultiple(of: 2) ? 1.1 : 3.7
                    let camera = ship.frame(yaw: yaw, pitch: pitch, aspect: aspect, reference: 0)
                    for p in ship.envelope {
                        let screen = SIMD2(dot(p, right), dot(p, up)) / (1 - dot(p, eye) / 21)
                        let delta = (screen - SIMD2(camera.z, camera.w)) * camera.y
                        worst = max(worst, abs(delta.x / aspect), abs(delta.y))
                    }
                }
            }
        }
        #expect(worst <= 0.921)
    }

    @Test("Esc closes the event feed before leaving the port")
    func escape() {
        #expect(EscapeRouter.target(in: EscapeContext(portOpen: true)) == .closePort)
        #expect(EscapeRouter.target(in: EscapeContext(feedOpen: true, portOpen: true)) == .closeFeed)
    }

    @Test("Manual views hold their angle and Reduce Motion disables automatic cuts")
    func camera() {
        for action in [true, false] {
            #expect(FlightCamera.auto.showsCockpit(action: action, reduced: true))
            #expect(FlightCamera.auto.showsCockpit(action: action, reduced: false) == !action)
            #expect(FlightCamera.cockpit.showsCockpit(action: action, reduced: false))
            #expect(!FlightCamera.exterior.showsCockpit(action: action, reduced: false))
        }
    }
}
