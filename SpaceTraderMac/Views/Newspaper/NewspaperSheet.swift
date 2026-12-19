// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

/// UI-ENC-071: the styled broadsheet: masthead in New York serif with a rule and date line, serif headlines in one or
/// two balanced columns, Close as the default button and Esc. It reads only the `Newspaper` it was given.
struct NewspaperSheet: View {
    @Environment(GameSession.self) private var session
    let paper: Newspaper

    var body: some View {
        VStack(spacing: 14) {
            if let state = session.state {
                let model = NewspaperSheetModel.make(paper: paper, state: state)
                VStack(spacing: 6) {
                    Text(verbatim: model.masthead)
                        .font(PMFont.masthead)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(AXID.Newspaper.masthead)
                    Rectangle().frame(height: 2)
                    Text(verbatim: model.dateLine)
                        .scaledFont(.caption, design: .serif).textCase(.uppercase)
                        .foregroundStyle(PMColor.textSecondary)
                    Rectangle().frame(height: 1)
                }
                ScrollView {
                    LocationScene(section: .bridge, system: SystemCardModel.make(state: state, system: state.commander.currentSystem))
                        .frame(height: 108)
                        .saturation(0.34)
                        .overlay(alignment: .bottom) { Rectangle().fill(PMColor.accent).frame(height: 2) }
                    HStack(alignment: .top, spacing: 18) {
                        ForEach(Array(model.columns.enumerated()), id: \.offset) { column, lines in
                            if column > 0 { Divider() }
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { row, line in
                                    let index = column == 0 ? row : model.columns[0].count + row
                                    Text(verbatim: line)
                                        .scaledFont(.title3, weight: .semibold, design: .serif)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .accessibilityIdentifier(AXID.Newspaper.headline(index))
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 380)
            }
            HStack {
                Spacer()
                Button("Close") { session.dismissPresentation() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(PMButtonStyle(kind: .primary))
                    .accessibilityIdentifier(AXID.Decision.newspaperClose)
            }
        }
        .padding(PMSpace.xl)
        .frame(width: 560)
        // UI-KEYS-021: Esc and ⌘. press the only button.
        .sheetEscape { session.dismissPresentation() }
        .background { InstrumentBacking() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Newspaper.sheet)
    }
}
