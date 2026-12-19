// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecArt
import ParsecEngine
import ParsecPersistence
import SwiftUI

/// UI-ENC-082: the full-window game-over card (SCORE-015 order): vignette, ending and cause, score, high-score outcome,
/// career card and actions.
struct GameOverView: View {
    @Environment(GameSession.self) private var session
    /// The game's ruleset table, read when the card appears and after each recording (for "already recorded" ranks).
    @State private var table: HighScoreTable?

    var body: some View {
        Group {
            if let state = session.state,
               let model = GameOverCardModel.make(state: state, recorded: session.recordedScore, lastStep: session.lastStep,
                                                  table: table, stats: session.careerStats) {
                GameOverContent(model: model)
            }
        }
        .onAppear(perform: loadTable)
        .onChange(of: session.highScoresRevision) { loadTable() }
    }

    private func loadTable() {
        guard let ruleset = session.state?.rulesetID else { return }
        table = try? session.highScoreStore.table(for: ruleset)
    }
}

/// UI-ENC-082: the result and career share the space below the bars. Only the career details may need to scroll.
struct GameOverContent: View {
    let model: GameOverCardModel
    @Environment(GameSession.self) private var session
    @Environment(\.openWindow) private var openWindow
    @Environment(\.pmScale) private var scale

    var body: some View {
        VStack(spacing: PMSpace.m * scale) {
            HStack(spacing: PMSpace.l * scale) {
                result
                    .frame(maxWidth: .infinity)
                career.scrollVerticallyIfNeeded()
                    .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)
            actions
                .fixedSize()
        }
        .pmPadding(.all, PMSpace.l)
        .frame(maxWidth: 1400 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(PMColor.textPrimary)
        .accessibilityElement(children: .contain)
        .probed(AXID.GameOver.card)
    }

    private var result: some View {
        VStack(spacing: PMSpace.m * scale) {
            GameOverArt(end: model.end, ship: model.career.shipType, shipInput: session.state.map { ArtAdapters.playerShipInput($0) })
                .aspectRatio(ShipPanelSize.endingAspect, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel * scale))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(EndingText.scene(model.end)))
                .accessibilityAddTraits(.isImage)
                .probed(AXID.GameOver.vignette)
            VStack(spacing: PMSpace.s * scale) {
                Text(Names.ending(model.end))
                    .pmFont(.title)
                    .accessibilityAddTraits(.isHeader)
                if let cause = model.cause {
                    Text(verbatim: CareerText.cause(cause))
                        .foregroundStyle(PMColor.textSecondary)
                }
                Text(verbatim: CareerText.score(model.scoreText))
                    .pmFont(.title)
                    .monospacedDigit()
                    .foregroundStyle(PMColor.accent)
                    .probed(AXID.GameOver.score)
                if let outcome = model.highScoreText {
                    Text(verbatim: outcome)
                        .foregroundStyle(PMColor.textSecondary)
                        .probed(AXID.GameOver.highScore)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .contain)
            .probed(AXID.GameOver.result)
        }
    }

    private var career: some View {
        CareerCardView(card: model.career, inGame: true)
            .background(PMColor.panel, in: RoundedRectangle(cornerRadius: PMRadius.panel * scale))
            .accessibilityElement(children: .contain)
            .probed(AXID.GameOver.career)
    }

    private var actions: some View {
        HStack(spacing: PMSpace.m * scale) {
            Button("Main Menu") { session.requestCloseGame() }
                .probed(AXID.GameOver.mainMenu)
            Button("High Scores") {
                // The window opens at this game's ruleset (UI-ENC-087) and highlights the new rank (UI-ENC-089).
                session.highScoresRevision += 1
                openWindow(id: HighScoresWindowView.windowID)
            }
            .probed(AXID.GameOver.highScores)
            ShareLink(item: CareerCardImage(card: model.career),
                      preview: SharePreview(CareerText.shareTitle(commander: model.career.commanderName),
                                            image: Image(systemName: model.vignette.symbol)))
                .probed(AXID.GameOver.share)
            Button("Show Logbook") { session.showLogbook(tab: .log) }
                .probed(AXID.LogbookLinks.gameOverShowLogbook)
            Button("New Game…") { session.requestNewGame() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(PMButtonStyle(kind: .primary))
                .probed(AXID.GameOver.newGame)
        }
        // UI-PG-070: the console's buttons.
        .buttonStyle(PMButtonStyle())
    }
}

/// ART-END-001: what each ending scene shows, for VoiceOver.
enum EndingText {
    static func scene(_ end: GameEndType) -> LocalizedStringResource {
        switch end {
        case .killed: "Your ship drifts in pieces among cooling debris."
        case .retired: "Your ship comes to rest in low orbit as the sun sets behind the planet."
        case .boughtMoon: "Your ship stands on the landing pad of your own moon base, the planet large in the black sky."
        case .boughtMoonGirl: "Two ships stand on the landing pads of your moon base, two windows lit, the planet large in the black sky."
        }
    }
}
