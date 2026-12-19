// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

struct BerthWindow: View {
    @Environment(GameSession.self) private var session
    @Environment(\.accessibilityPreferences) private var prefs

    var body: some View {
        if let state = session.state {
            let local = SystemCardModel.make(state: state, system: state.commander.currentSystem)
            LocationScene(section: .bridge, system: local)
                .overlay {
                    // Keep the berth near the planet, with a solid surface under the instrument text.
                    LinearGradient(colors: [PMColor.space.opacity(0.18), PMColor.panel],
                                   startPoint: .leading, endPoint: UnitPoint(x: 0.1, y: 0.5))
                }
                .overlay { if prefs.increaseContrast || prefs.reduceTransparency { PMColor.panel } }
                .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel))
                .accessibilityHidden(true)
        }
    }
}

struct PortView: View {
    @Environment(GameSession.self) private var session
    @Environment(\.pmScale) private var scale
    let state: GameState
    let back: () -> Void
    @State private var focus: Inspection?
    @State private var good = TradeItemType.water
    private enum Inspection { case ship, cargo }
    @Environment(\.accessibilityPreferences) private var prefs
    @Environment(\.appearsActive) private var active

    var body: some View {
        let local = SystemCardModel.make(state: state, system: state.commander.currentSystem)
        ZStack(alignment: .bottomLeading) {
            LocationScene(section: .bridge, system: local)
            if active && !prefs.reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
                    DockAtmosphere(time: time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60))
                }
            }
            Plate(.canopy, stretch: true).blendMode(.screen)
            LinearGradient(colors: [.clear, .clear, PMColor.space.opacity(0.97)], startPoint: .top, endPoint: .bottom)
            LinearGradient(colors: [PMColor.space.opacity(0.76), .clear, .clear], startPoint: .leading, endPoint: .trailing)
            VStack(alignment: .leading, spacing: 12 * scale) {
                if focus == .ship {
                    HullInspection(input: ArtAdapters.playerShipInput(state))
                        .frame(width: 712 * scale, height: 274 * scale)
                }
                if focus == .cargo, let cargo = session.bridgeCargo {
                    CargoInspection(model: cargo, good: $good, trade: back)
                        .frame(width: 712 * scale, height: 274 * scale)
                }
                HStack(spacing: 8 * scale) {
                    Circle().fill(PMColor.profit).frame(width: 7 * scale, height: 7 * scale)
                    Text("DOCKED").tracking(3)
                    Text("·")
                    Text(SystemText.techLevel(local.techLevel))
                    Text("·")
                    Text(SystemText.government(local.government))
                    PMButton(title: "Your ship", systemImage: "rotate.3d", help: "Examine your ship in the berth", identifier: "port.hull") {
                        focus = focus == .ship ? nil : .ship
                    }
                    PMButton(title: "Cargo", systemImage: "shippingbox", help: "Inspect cargo and local prices", identifier: "port.hold") {
                        focus = focus == .cargo ? nil : .cargo
                    }
                    if focus != nil {
                        PMButton(title: "Close", systemImage: "xmark", help: "Return to the view across the port",
                                 identifier: "port.return") { focus = nil }
                    }
                }
                .pmFont(.value).foregroundStyle(PMColor.textPrimary)
                Text(verbatim: local.name).font(PMFont.logotype).foregroundStyle(PMColor.textPrimary)
                HStack(spacing: 10 * scale) {
                    PMButton(title: "Trade & navigate", systemImage: "arrow.left.arrow.right", kind: .primary,
                             help: "Return to cargo and the chart", identifier: "port.trade", action: back)
                    ForEach([Section.shipyard, .outfitter, .crew, .bank, .quests]) { section in
                        PMButton(title: section.title, systemImage: section.systemImage, key: section.keyCap, help: section.title,
                                 identifier: "port.\(section.rawValue)") {
                            back()
                            session.selectedSection = section
                        }
                    }
                }
                if !ShipyardModel.make(state: state).hasShipsForSale {
                    Text("No ships for sale in this system").pmFont(.body).foregroundStyle(PMColor.textSecondary)
                }
            }
            .padding(.horizontal, 72 * scale)
            .padding(.bottom, (focus == nil ? 62 : 24) * scale)
            .animation(prefs.reduceMotion ? nil : .easeOut(duration: 0.2), value: focus)
        }
        .accessibilityElement(children: .contain)
        .onAppear { good = session.marketSelection ?? .water }
    }
}

enum FlightCamera: Int, CaseIterable {
    case auto, cockpit, exterior

    var title: LocalizedStringResource {
        switch self {
        case .auto: "Auto"
        case .cockpit: "Cockpit"
        case .exterior: "Exterior"
        }
    }

    func showsCockpit(action: Bool, reduced: Bool) -> Bool {
        switch self {
        case .auto: reduced || !action
        case .cockpit: true
        case .exterior: false
        }
    }
}

struct CameraSwitch: View {
    @AppStorage("flight.camera") private var mode = 0
    var body: some View {
        let selected = FlightCamera(rawValue: mode) ?? .auto
        PMButton(title: selected.title, systemImage: "video", key: "⌥⌘V", help: "Switch between automatic, cockpit and exterior views",
                 identifier: "flight.camera") {
            mode = (selected.rawValue + 1) % FlightCamera.allCases.count
        }
        .accessibilityLabel(Text(selected.title))
        .keyboardShortcut("v", modifiers: [.command, .option])
        .fixedSize()
    }
}

/// Project small particles past the cockpit as the ship accelerates.
struct WarpDust: View {
    let progress: Double
    var body: some View {
        Canvas { ctx, size in
            let cx = size.width / 2
            let cy = size.height / 2
            for i in 1...140 {
                let theta = Double(i) * 2.39996323
                let z = 0.09 + (Double(i) * 0.61803 + 3 * (1 - progress)).truncatingRemainder(dividingBy: 1)
                let distance = 0.16 / z
                let x = cx * cos(theta) * distance
                let y = cy * sin(theta) * distance
                let stretch = 1 + 0.3 * sin(.pi * progress)
                var line = Path()
                line.move(to: CGPoint(x: cx + x, y: cy + y))
                line.addLine(to: CGPoint(x: cx + stretch * x, y: cy + stretch * y))
                ctx.stroke(line, with: .color(.white.opacity(0.42)), lineWidth: 0.85)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Work lights catch dust drifting up on warm air inside the pressurised bay.
struct DockAtmosphere: View {
    let time: Double

    var body: some View {
        Canvas { ctx, size in
            ctx.blendMode = .plusLighter
            let w = size.width, h = size.height
            for i in 1...105 {
                let j = Double(i)
                let speed = Double(1 + i % 4)
                let x = (j * 0.618034).truncatingRemainder(dividingBy: 1) + 0.017 * sin(j + time * .pi / 6)
                let y = 1 - (j * 0.41421 + time * speed / 60).truncatingRemainder(dividingBy: 1)
                let r = 0.35 * speed
                let light = max(0, sin(.pi * y) * (0.34 + 0.18 * cos(23 * x + j)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * x, y: h * y, width: r, height: r)), with: .color(.white.opacity(light)))
            }
            let c = CGPoint(x: 0.714 * w, y: h * 0.117)
            ctx.opacity = 0.14 + 0.044 * sin(time * .pi)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [.orange, .clear]),
                                                                                 center: c, startRadius: 0, endRadius: h * 0.57))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
