// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest

/// Opt in to the two full screenshot walks with scripts/export-screenshots.sh --manual.
/// The fast checks for ending and chart actions run in WindowFitUITests.
@MainActor
extension ManualQAUITests {
    func testMinimumWindowFit() { checkScreens("min") }
    func testDefaultWindowFit() { checkScreens("default") }

    private func checkScreens(_ size: String) {
        continueAfterFailure = true
        let extra = ["-PMWindowSize", size]
        func capture(_ name: String, _ window: XCUIElement) {
            checkWindow(window, name: "qa-manual-fit-\(size)-\(name)")
        }
        for group in UISurfaceCatalog.Group.allCases {
            walk(group, extra: extra) { visit in
                let window = windowElement(containing: visit.root)
                capture(visit.surface.name, window)
            }
        }
        relaunch(["-PMResetState", "-PMScenario", "fleetYard", "-PMAudio", "off", "-PMFlavor", "template"] + extra)
        waitFor(AXID.Bridge.root)
        click("port.visit")
        capture("port", mainWindow)
        click("port.hold")
        click("hold.item.3")
        capture("hold", mainWindow)
        click("hold.trade")
        click("port.visit")
        click("port.hull")
        waitFor("inspect.rotate")
        capture("hull", mainWindow)
        click("inspect.expand")
        waitFor("inspect.close")
        capture("expanded", mainWindow)
        click("inspect.close")
        click("port.return")
        click("port.shipyard")
        waitFor("inspect.rotate")
        capture("yard", mainWindow)
        click("shipyard.designer")
        waitFor("designer.root")
        capture("designer", mainWindow)
        openPage("outfitter")
        waitFor("outfitter.root")
        capture("gear", mainWindow)
    }

    private func checkWindow(_ window: XCUIElement, name: String) {
        shoot(name, window)
        guard let snap = try? window.snapshot() else { return XCTFail("Missing snapshot for \(name)") }
        checkClipping(snap, window: window.frame, surface: name)
        let bounds = snap.frame.insetBy(dx: -1, dy: -1)
        func visit(_ e: XCUIElementSnapshot, scrolling: Bool) {
            let scroll = scrolling || Self.scrollingTypes.contains(e.elementType)
            // Map accessibility children include off-screen systems reachable by panning.
            if e.identifier.hasPrefix("bridge.miniChart.system.") || e.identifier.hasPrefix("galaxy.system.") ||
                e.identifier.hasPrefix("galaxyWindow.system.") { return }
            if !scroll && [.button, .checkBox, .switch, .textField, .slider, .popUpButton, .radioButton].contains(e.elementType),
               !bounds.contains(e.frame), !e.frame.isEmpty {
                XCTFail("\(name) \(e.identifier) \(e.label) \(e.frame) outside \(bounds)")
            }
            for child in e.children { visit(child, scrolling: scroll) }
        }
        visit(snap, scrolling: false)
    }
}
