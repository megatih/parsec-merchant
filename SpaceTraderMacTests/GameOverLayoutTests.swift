// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit
import ParsecEngine
import ParsecInsights
import SwiftUI
import Testing
@testable import ParsecMerchant

/// UI-ENC-082…085, STAT-021: check the contents, not just the outer card, against the same area as the Bridge.
@MainActor
@Suite("Ending layout", .serialized)
struct GameOverLayoutTests {
    private let actions = [AXID.GameOver.mainMenu, AXID.GameOver.highScores, AXID.GameOver.share,
                           AXID.LogbookLinks.gameOverShowLogbook, AXID.GameOver.newGame]

    @Test("All four endings and their actions fit the Bridge sizes and text-size minima")
    func endings() throws {
        let sizes = BridgeLayoutTests.sizes + PMScale.textSteps.dropFirst().map { PMScale.minimumSize(floor: $0) }
        for end in GameEndType.allCases {
            let session = try TestSessions.playing()
            let ranked = end == .boughtMoon || end == .boughtMoonGirl
            try TestSessions.edit(session) {
                $0.phase = .gameOver(end)
                $0.commander.name = "Alexandra Montgomery"
                $0.commander.shipName = "The Last Voyage of the Constellation"
                $0.commander.cash = 98_765_432
                $0.commander.kills.pirates = 1234
                $0.ironman = true
                $0.reloadCount = 1
                $0.cheatsUsed = !ranked
            }
            let state = try #require(session.state)
            let recorded: RecordedScore = ranked ? .outcome(.entered(rank: 10)) : .outcome(.excludedForCheats)
            var model = try #require(GameOverCardModel.make(state: state, recorded: recorded, lastStep: nil,
                                                           table: nil, stats: CareerStats()))
            model.career.stats?.bestTrade = BestSale(item: .narcotics, quantity: 20, profit: 123_456, day: 2, system: 1)
            model.career.stats?.encountersWon = 1234
            model.career.stats?.encountersFled = 567
            model.career.stats?.encountersSurrendered = 89
            model.career.stats?.systemsVisited = 128
            model.career.stats?.systemCount = 128
            model.career.stats?.parsecsTravelled = 12_345
            model.career.stats?.achievementsUnlocked = 15
            if end == .killed { model.cause = .destroyedBy(badge: .pirate, ship: .grasshopper) }
            for size in sizes {
                try check(model, session: session, size: size)
            }
            if end == .killed {
                model.cause = .reactorMeltdown
                try check(model, session: session, size: PMScale.designSize)
            }
            // Reopening an ended save can omit the cause and log-derived figures.
            let reopened = try #require(GameOverCardModel.make(state: state, recorded: .alreadyRecorded, lastStep: nil, table: nil))
            try check(reopened, session: session, size: PMScale.designSize)
        }
    }

    private func check(_ model: GameOverCardModel, session: GameSession, size: CGSize) throws {
        let scale = PMScale.scale(for: size)
        let area = CGSize(width: size.width, height: size.height - 80 * scale)
        let view = GameOverContent(model: model)
            .environment(\.pmScale, scale).environment(\.textScale, scale)
            .font(AppFontMetrics.font(.body, scale: scale))
            .environment(\.colorScheme, .dark)
            .background(PMColor.space)
        let (host, elements) = ShellRender.probe(view, session: session, size: area)
        let label = "\(model.end) at \(size)"
        let bounds = CGRect(origin: .zero, size: area).insetBy(dx: -0.5, dy: -0.5)
        let regions = [AXID.GameOver.vignette, AXID.GameOver.result, AXID.GameOver.career] + actions
        for id in regions + [AXID.GameOver.score, AXID.GameOver.highScore] {
            let frame = try #require(elements[id]?.frame, "\(label) missing \(id)")
            #expect(!frame.isEmpty && bounds.contains(frame), "\(label) \(id) \(frame)")
            if actions.contains(id) {
                #expect(min(frame.width, frame.height) >= PointerTarget.minimum * scale - 1, "\(label) \(id) \(frame)")
            }
        }
        let scene = try #require(elements[AXID.GameOver.vignette]?.frame)
        #expect(abs(scene.width - scene.height * ShipPanelSize.endingAspect) < 2, "\(label) \(scene)")
        let problems = BridgeLayoutTests.overlaps(regions, elements)
        #expect(problems.isEmpty, "\(label) \(problems)")
        #expect(!ShellRender.descendants(of: host).contains { $0 is NSScrollView }, "\(label) needs scrolling")
        if size == PMScale.designSize, model.career.stats != nil {
            let suffix = model.cause == .reactorMeltdown ? "-reactor" : ""
            print("QA picture: \(ShellRender.save(host, name: "ending-\(model.end)\(suffix)"))")
        }
    }
}
