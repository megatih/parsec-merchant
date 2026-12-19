// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest

@MainActor
final class FlightUITests: ParsecUITestCase {
    override var launchSeed: UInt64 { UITestFixtures.shellWalkSeed }
    override var launchArguments: [String] {
        UITestFixtures.launchArguments(seed: launchSeed) + ["-PMWindowPoints", "1440x860"]
    }

    func testMouseInspectionAtYard() {
        relaunch(["-PMResetState", "-PMScenario", "fleetYard", "-PMAudio", "off", "-PMFlavor", "template"])
        waitFor(AXID.Bridge.root)
        func drag(_ name: String) {
            let control = waitFor("inspect.rotate")
            click("inspect.reset")
            func angle() -> Int? {
                (control.value as? String).flatMap { Int($0.dropLast()) }
            }
            let origin = control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: -62))
            let right = origin.withOffset(CGVector(dx: 71, dy: 0))
            origin.click(forDuration: 0.16, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.18)
            expect("drag right moves the near side to the right") { (angle() ?? 31) < 6 }
            let shot = XCTAttachment(screenshot: mainWindow.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
            click("inspect.zoom")
            right.click(forDuration: 0.16, thenDragTo: origin, withVelocity: .slow, thenHoldForDuration: 0.18)
            expect("reverse drag restores the original angle while zoomed") { abs((angle() ?? 0) - 31) <= 2 }
            click("inspect.reset")
        }
        click("port.visit")
        click("port.hull")
        drag("port-inspection")
        click("inspect.expand")
        waitFor("inspect.close")
        expect("the inspection sheet accepts input") { self.element("inspect.close").isHittable }
        let expanded = XCTAttachment(screenshot: mainWindow.screenshot())
        expanded.name = "expanded-inspection"
        expanded.lifetime = .keepAlways
        add(expanded)
        click("inspect.close")
        click("port.return")
        click("port.shipyard")
        drag("shipyard-inspection")
        click("shipyard.designer")
        waitFor("designer.root")
        drag("designer-inspection")
        openPage("outfitter")
        drag("outfitter-inspection")
    }

    func testBerthInspectionAndCamera() throws {
        func capture(_ name: String) {
            let shot = XCTAttachment(screenshot: mainWindow.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        capture("welcome")
        click(AXID.Welcome.quickStart)
        waitFor(AXID.Bridge.root)
        capture("bridge")
        click("port.visit")
        waitFor("port.root")
        capture("port")
        click("port.hold")
        click("hold.item.3")
        capture("cargo")
        click("hold.trade")
        click("port.visit")
        click("port.hull")
        waitFor("inspect.rotate")
        capture("ownship")
        click("port.return")
        click("port.shipyard")
        waitFor("inspect.rotate")
        capture("hangar")
        click("inspect.rotate")
        click("inspect.zoom")
        capture("detail")
        openPage("crew")
        waitFor("crew.root")
        capture("crew")
        openPage("bank")
        waitFor("bank.loan")
        capture("bank")
        openPage("galaxy")
        waitFor(AXID.Galaxy.section.map)
        capture("chart")
        openPage("bridge")
        chooseMenuItem("Game", "Retire…")
        waitFor(AXID.Dialog.retireSheet)
        click(AXID.Dialog.retireConfirm)
        waitFor(AXID.GameOver.card)
        RunLoop.current.run(until: Date().addingTimeInterval(4.2))
        capture("retirement")
        relaunch(UITestFixtures.ambushLaunchArguments + ["-PMWindowPoints", "1440x860"])
        let camera = waitFor("flight.camera")
        func selectCamera(_ label: String) {
            for _ in 0..<2 where !camera.label.contains(label) {
                let previous = camera.label
                camera.click()
                expect("the camera changed from \(previous)") { camera.label != previous }
            }
            XCTAssertTrue(camera.label.contains(label), "Expected \(label), got \(camera.label)")
        }
        selectCamera("Cockpit")
        capture("cockpit")
        selectCamera("Exterior")
        waitFor(AXID.Encounter.attack)
        capture("exterior")
        selectCamera("Auto")
        for _ in 0..<UITestFixtures.ambushExpectedAttacks { click(AXID.Encounter.attack) }
        waitFor(AXID.Bridge.root)
    }
}
