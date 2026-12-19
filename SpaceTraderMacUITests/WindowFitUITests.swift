// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest

@MainActor
final class WindowFitUITests: ParsecUITestCase {
    override var launchArguments: [String] {
        UITestFixtures.launchArguments(seed: UITestFixtures.shellWalkSeed) + ["-PMWindowSize", "min"]
    }

    /// UI-ENC-082, LOG-035: all actions work without scrolling to reveal them.
    func testEndingActionsAtMinimumSize() {
        for end in ["killed", "retired", "boughtMoon", "boughtMoonGirl"] {
            let size = end == "retired" ? "default" : "min"
            relaunch(["-PMResetState", "-PMScenario", "ending:\(end)", "-PMAudio", "off", "-PMFlavor", "template", "-PMWindowSize", size])
            let card = waitFor(AXID.GameOver.card)
            if size == "default" {
                // Exercise the live layout change as well as launching at minimum size.
                XCTAssertTrue(waitFor(AXID.GameOver.newGame).isHittable)
                let target = mainWindow.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3))
                for offset in [1.0, -3, 3] where mainWindow.frame.width > 1201 {
                    let corner = mainWindow.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
                        .withOffset(CGVector(dx: offset, dy: offset))
                    corner.click(forDuration: 0.4, thenDragTo: target, withVelocity: .fast, thenHoldForDuration: 0.1)
                }
            }
            XCTAssertEqual(mainWindow.frame.width, 1200, accuracy: 1)
            let bounds = card.frame.insetBy(dx: -1, dy: -1)
            XCTAssertTrue(mainWindow.frame.contains(card.frame))
            XCTAssertEqual(mainWindow.scrollViews.count, 0, end)
            for id in [AXID.GameOver.mainMenu, AXID.GameOver.highScores, AXID.GameOver.share, AXID.GameOver.showLogbook, AXID.GameOver.newGame] {
                let control = waitFor(id)
                XCTAssertTrue(bounds.contains(control.frame) && control.isHittable, "\(end) \(id) \(control.frame)")
            }
            let shot = XCTAttachment(screenshot: mainWindow.screenshot())
            shot.name = "ending-\(end)"
            shot.lifetime = .keepAlways
            add(shot)
            click(AXID.GameOver.showLogbook)
            click(AXID.Logbook.backToSummary)
            waitFor(AXID.GameOver.card)
            if end == "retired" {
                app.typeKey(.return, modifierFlags: [])
                waitFor(AXID.NewGame.sheet)
                click(AXID.NewGame.cancel)
            }
        }
    }

    /// UI-SHELL-071: the ship preview, final price and purchase controls share the same sheet.
    func testPurchaseReviewFits() {
        let base = UITestFixtures.launchArguments(seed: UITestFixtures.shellWalkSeed)
        for (size, extra) in [("Minimum", ["-PMWindowSize", "min"]), ("Default", ["-PMWindowSize", "default"]),
                              ("Large", LargestTextSizeUITests.arguments)] {
            if size != "Minimum" { relaunch(base + extra) }
            click(AXID.Welcome.quickStart)
            openPage("shipyard")
            click(AXID.A11y.shipyardBuy("flea"))
            let review = waitFor(AXID.A11y.shipPurchaseSheet)
            XCTAssertTrue(mainWindow.frame.contains(review.frame))
            for id in [AXID.A11y.shipPurchaseCancel, AXID.A11y.shipPurchaseBuy] {
                let button = waitFor(id)
                XCTAssertTrue(review.frame.contains(button.frame) && button.isHittable, id)
            }
            let shot = XCTAttachment(screenshot: mainWindow.screenshot())
            shot.name = "purchase-\(size)"
            shot.lifetime = .keepAlways
            add(shot)
            click(AXID.A11y.shipPurchaseCancel)
        }
    }

    /// MAP-067, UI-PG-062: the optional legend and route plan can be open at the same time.
    func testRouteAndLegendAtMinimumSize() {
        click(AXID.Welcome.quickStart)
        click(AXID.Bridge.targetNext)
        openPage("galaxy")
        let chart = AXID.Galaxy.section
        click(chart.legendToggle)
        waitFor(chart.legend)
        chooseMenuItem("Game", "Plot Route…")
        waitFor(chart.routeHop(1))
        for id in [chart.routeClear, chart.warp] {
            let control = waitFor(id)
            XCTAssertTrue(mainWindow.frame.contains(control.frame), id)
            XCTAssertTrue(control.isHittable, id)
        }
        click(chart.routeClear)
        expect("Clear dismisses the route") { !self.element(chart.routePanel).exists }
    }
}
