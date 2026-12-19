// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest

/// A11Y-048 / UI-ENC-103: the README screenshots. Runs only when the runner sees `PM_EXPORT_SCREENSHOTS=1` (xcodebuild passes
/// `TEST_RUNNER_PM_EXPORT_SCREENSHOTS=1`); `verify.sh --ui` therefore skips it. `scripts/export-screenshots.sh` exports the
/// `readme-*` attachments to `docs/screenshots/` (A11Y-049).
final class ReadmeScreenshotUITests: ParsecUITestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PM_EXPORT_SCREENSHOTS"] == "1",
                          "README screenshots are exported only with PM_EXPORT_SCREENSHOTS=1")
        try await super.setUp()
    }

    /// A fixed seed, template flavor, no audio, no tips, fast travel, the default window, light appearance.
    override var launchArguments: [String] { UITestFixtures.launchArguments + ["-PMAppearance", "light"] }

    @MainActor
    func testExportReadmeScreenshots() throws {
        // covers: A11Y-048, UI-ENC-103
        shoot("readme-welcome")
        click(AXID.Welcome.quickStart)
        expect("the Quick Start game runs") { subtitle.hasPrefix("Day 0") }
        openPage("bridge")
        click(AXID.Bridge.targetNext)
        shoot("readme-bridge")
        openPage("crew")
        waitFor("crew.root")
        shoot("readme-personnel")
        openPage("status")
        waitFor("inspector.root")
        shoot("readme-status")
        openPage("galaxy")
        let g = AXID.Galaxy.section
        if !element(g.legend).exists { click(g.legendToggle) }
        chooseMenuItem("Game", "Plot Route…")
        waitFor(g.routePanel)
        let heatmap = element("galaxy.heatmap")
        if heatmap.waitForExistence(timeout: 3) {
            heatmap.click()
            let water = app.menuItems["Water"].firstMatch
            if water.waitForExistence(timeout: 2) { water.click() } else { type(XCUIKeyboardKey.escape.rawValue, []) }
        }
        shoot("readme-galaxy")
        openPage("logbook")
        selectLogbookTab("Statistics")
        shoot("readme-logbook-statistics")
        selectLogbookTab("Achievements")
        shoot("readme-achievements")
        selectLogbookTab("Captain's Log")

        // Use a shipyard that sells hulls and supports the designer.
        relaunch(["-PMResetState", "-PMScenario", "fleetYard", "-PMAudio", "off", "-PMFlavor", "template", "-PMAppearance", "light"])
        waitFor(AXID.Bridge.root)
        openPage("shipyard")
        click("shipyard.designer")
        waitFor("designer.root")
        shoot("readme-shipyard-designer")

        relaunch(UITestFixtures.ambushLaunchArguments + ["-PMAppearance", "light"])
        waitFor(AXID.Encounter.view)
        click(AXID.Encounter.attack)
        waitFor(AXID.Encounter.logRow(1))
        shoot("readme-encounter")
        let view = element(AXID.Encounter.view)
        var presses = 0
        while view.exists, presses < UITestFixtures.ambushMaxAttacks {
            let attack = element(AXID.Encounter.attack)
            if attack.exists, attack.isEnabled {
                attack.click()
                presses += 1
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        waitFor(AXID.Arrival.card)
        openArrivalReport()
        shoot("readme-arrival")
        closeArrivalReport()
        type("n", [.command, .shift])
        if element(AXID.Dialog.confirmationConfirm).waitForExistence(timeout: 2) { click(AXID.Dialog.confirmationConfirm) }
        waitFor(AXID.Newspaper.sheet)
        shoot("readme-newspaper")
        click(AXID.Newspaper.close)
        retireGame()
        waitFor(AXID.GameOver.card)
        shoot("readme-gameover")

        for (ending, name) in [("boughtMoon", "moon"), ("boughtMoonGirl", "moon-ziyal"), ("killed", "killed")] {
            relaunch(["-PMResetState", "-PMScenario", "ending:\(ending)", "-PMWindowSize", "min", "-PMAudio", "off", "-PMFlavor", "template"])
            waitFor(AXID.GameOver.card)
            shoot("readme-\(name)")
        }

        relaunch(UITestFixtures.launchArguments + ["-PMAppearance", "dark"])
        click(AXID.Welcome.quickStart)
        expect("the Quick Start game runs") { subtitle.hasPrefix("Day 0") }
        openPage("bridge")
        click(AXID.Bridge.targetNext)
        shoot("readme-bridge-dark")
    }

    private func shoot(_ name: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))  // let springs settle
        let a = XCTAttachment(screenshot: mainWindow.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
