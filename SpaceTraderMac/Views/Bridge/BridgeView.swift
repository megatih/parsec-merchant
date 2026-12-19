// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

/// The Bridge (⌘1, PRD §4.2): System Information, Cargo, the Short-Range Chart and the Target System on one fixed
/// page. Nothing scrolls, nothing collapses, and the same elements are present at every window size.
struct BridgeView: View {
    @Environment(GameSession.self) private var session
    @Environment(\.pmScale) private var scale

    @State private var exploring = false
    @Environment(\.accessibilityPreferences) private var prefs

    var body: some View {
        if let state = session.state, let cargo = session.bridgeCargo {
            ZStack {
                if exploring {
                    PortView(state: state) { exploring = false }
                        .transition(.opacity)
                        .escapeHandler(.closePort, active: exploring) { exploring = false }
                } else {
                    GeometryReader { geo in
                        let layout = BridgeLayout.make(size: geo.size, scale: scale)
                        ZStack(alignment: .topLeading) {
                            place(BridgeSystemPanel(state: state)
                                .overlay(alignment: .bottomTrailing) {
                                    PMButton(title: "Port", systemImage: "viewfinder", kind: .primary, help: "Look out across the port",
                                             identifier: "port.visit") { exploring = true }
                                        .keyboardShortcut("p", modifiers: [.option, .command])
                                        .padding(PMSpace.s * scale)
                                }, layout.system)
                            place(BridgeCargoPanel(model: cargo, rowHeight: layout.rowHeight), layout.cargo)
                            place(BridgeChartPanel(), layout.chart)
                            place(BridgeTargetPanel(model: .make(state: state, isModal: session.isInputLocked)), layout.target)
                        }
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                        .background {
                            LocationScene(section: .bridge, system: SystemCardModel.make(state: state, system: state.commander.currentSystem))
                            PMColor.space.opacity(0.42)
                            Plate(.canopy, stretch: true).blendMode(.screen)
                        }
                    }
                }
            }
            .animation(prefs.reduceMotion ? nil : .easeInOut(duration: 0.24), value: exploring)
            .accessibilityElement(children: .contain)
            .probed(exploring ? "port.root" : BridgeID.root)
        }
    }

    private func place(_ view: some View, _ frame: CGRect) -> some View {
        view.frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
    }
}
