// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit
import ParsecEngine
import ParsecInsights
import SwiftUI
import Testing
@testable import ParsecMerchant

@MainActor
@Suite("Window fit", .serialized)
struct WindowFitTests {
    @Test("MAP-067 UI-PG-062 route controls fit even on a long itinerary")
    func routes() throws {
        let session = try BridgeFixtures.session(ruleset: .modern, .fullHold)
        let hops = (0..<18).map { RouteHop(from: $0, to: $0 + 1, viaWormhole: false, distance: 10, fuelBefore: 2,
                                          refuelUnits: 8, refuelCost: 16, cost: 20) }
        let route = Route(from: 0, to: 18, objective: .cheapest, hops: hops, totalJumps: 18, totalParsecs: 180,
                          estimatedCredits: 360, totalRefuelUnits: 144)
        session.plannedRoute = PlannedRoute(destination: 18, objective: .cheapest, route: route, generation: session.stateGeneration)
        for scope in [MapScope.galaxy, .galaxyWindow] {
            let ids = AXID.Map(scope)
            let windows = scope == .galaxy ? BridgeLayoutTests.sizes : [GalaxyWindowMetrics.minimumSize, GalaxyWindowMetrics.defaultSize]
            for window in windows {
                let scale = scope == .galaxy ? PMScale.scale(for: window) : 1
                let area = scope == .galaxy ? CGSize(width: window.width - 24 * scale, height: window.height - 140 * scale) : window
                let view = GalaxyMapView(scope: scope).environment(\.pmScale, scale).environment(\.textScale, scale)
                    .font(AppFontMetrics.font(.body, scale: scale)).environment(\.colorScheme, .dark)
                let (host, elements) = ShellRender.probe(view, session: session, size: area)
                let map = try #require(elements[ids.map]?.frame)
                for id in [ids.routeClear, ids.routePanel, ids.warp] {
                    let frame = try #require(elements[id]?.frame)
                    #expect(!frame.isEmpty && map.insetBy(dx: -1, dy: -1).contains(frame), "\(window) \(id) \(frame) outside \(map)")
                }
                #expect(BridgeLayoutTests.overlaps([ids.routePanel, ids.warp], elements).isEmpty)
                let routeFrame = try #require(elements[ids.routePanel]?.frame)
                #expect(!routeFrame.contains(CGPoint(x: map.midX, y: map.midY)), "Keep the chart centre available for panning")
                if window == windows.first { print("QA picture: \(ShellRender.save(host, name: "route-\(scope)"))") }
            }
        }
    }

    @Test("STAT-017 the three statistics charts fit alongside one another with a full commodity list")
    func statistics() throws {
        let session = try TestSessions.playing()
        var entries = TradeItemType.allCases.enumerated().map { index, item in
            let trade = TradeEntry(action: .sell, item: item, quantity: 10, total: 100_000, profit: (index - 4) * 12_345 + 1)
            return LogEntry(id: index, day: index, system: 0, worth: 100_000 * index, kind: .trade(trade))
        }
        for (index, ship) in ShipType.buyable.enumerated() {
            let record = EncounterRecord(type: .pirateAttack, opponent: ship, rounds: 1, outcome: .destroyed(ship),
                                         bounty: 0, minHullPercent: 80, killsAfter: Kills(pirates: index + 1))
            entries.append(LogEntry(id: entries.count, day: entries.count, system: 0, worth: 900_000, kind: .encounter(record)))
        }
        session.careerStats = CareerStats.fold(entries)
        let size = CGSize(width: 1176, height: 540)
        let view = StatisticsView().environment(\.colorScheme, .dark).background(PMColor.panel)
        let (host, elements) = ShellRender.probe(view, session: session, size: size)
        let charts = [AXID.Logbook.worthChart, AXID.Logbook.profitChart, AXID.Logbook.killsChart]
        for id in charts {
            let frame = try #require(elements[id]?.frame)
            #expect(CGRect(origin: .zero, size: size).contains(frame), "\(id) \(frame)")
        }
        #expect(BridgeLayoutTests.overlaps(charts, elements).isEmpty)
        print("QA picture: \(ShellRender.save(host, name: "statistics-full"))")
    }

    @Test("UI-PG-040 the Commander Status panels and Show Statistics fit together")
    func status() throws {
        let session = try BridgeFixtures.session(ruleset: .modern, .notices)
        for size in [PMScale.designSize, SceneMetrics.mainDefaultSize] {
            let (_, elements) = PageLayoutTests.render(session, page: .status, size: size)
            let panels = ["status.commander", "status.ship", "status.cargo", "status.finances", "status.crew", "status.quests",
                          AXID.LogbookLinks.inspectorShowStatistics]
            let page = try #require(elements["page.status"]?.frame)
            for id in panels {
                let frame = try #require(elements[id]?.frame)
                #expect(page.insetBy(dx: -1, dy: -1).contains(frame), "\(size) \(id) \(frame)")
            }
            #expect(BridgeLayoutTests.overlaps(panels, elements).isEmpty)
        }
    }

    @Test("UI-SHELL-065 UI-ENC-045 UI-ENC-058 sheets fit the minimum main window, including all ten goods")
    func sheets() throws {
        let session = try BridgeFixtures.session(ruleset: .modern, .fullHold)
        try TestSessions.edit(session) {
            $0.commander.ship.type = .grasshopper
            $0.commander.ship.escapePod = true
            $0.commander.ship.gadgets = [.fuelCompactor, .hiddenCargoBays]
            $0.commander.ship.weapons = [.morgansLaser, .quantumDisruptor]
            $0.commander.ship.hull = 1
            $0.commander.ship.fuel = 1
        }
        let state = try #require(session.state)
        let context = PlunderSheetContext(victimCargo: Array(repeating: 3, count: TradeItemType.allCases.count), source: .opponent)
        let pod = EscapePodReport.make(before: state, after: state, events: [.escapePodUsed(insurancePayout: 1_000)])
        let reactor = ReactorReport.make(before: state, after: state, events: [.reactorMeltdown])
        let routes: [SheetRoute] = [
            .cheatConsole, .developerTester, .priceDetails(.water), .serviceAmount(.fuel), .serviceAmount(.hull),
            .cargoDisposal(CargoDisposal(kind: .dump, item: .water, maximum: 6)),
            .cargoDisposal(CargoDisposal(kind: .jettison, item: .water, maximum: 6)),
            .plunder(context), .shipPurchase(.ship(.firefly)), .report(.escapePod(pod)), .report(.reactorMeltdown(reactor)),
            .narrative(.result(NarrativeResult(title: "Mission complete", message: "The crew has returned to the ship.")))
        ]
        for route in routes {
            checkSheet(SheetRouteView(route: route), session: session, name: route.key)
        }
        checkSheet(EncounterMakeRoomSheet(item: .ore), session: session, name: "make-room")
    }

    private func checkSheet<V: View>(_ content: V, session: GameSession, name: String) {
        let view = content.pmSheetChrome().environment(session).environment(HelpRouter()).background(PMColor.panel)
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        print("Sheet size \(name) \(size)")
        #expect(size.width > 0 && size.height > 0)
        #expect(size.width <= PMScale.designSize.width && size.height <= PMScale.designSize.height, "\(name) \(size)")
        let host = ShellRender.host(view, session: session, size: size)
        print("QA picture: \(ShellRender.save(host, name: "check-\(name)"))")
    }
}
