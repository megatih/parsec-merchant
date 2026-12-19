// SPDX-License-Identifier: GPL-2.0-or-later
import AppKit
import CoreTransferable
import ParsecEngine
import SwiftUI
import UniformTypeIdentifiers

/// UI-ENC-083: the career card. Also rendered as the shared PNG (UI-ENC-085), so it reads only its `CareerCard`.
struct CareerCardView: View {
    let card: CareerCard
    // The PNG keeps its original fixed dimensions. The in-game card uses the column width and interface scale.
    var inGame = false
    @Environment(\.pmScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: inGame ? PMSpace.s * scale : 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: card.commanderName).scaledFont(.title2, weight: .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(verbatim: CareerText.ship(card)).foregroundStyle(PMColor.textPrimary)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, PMSpace.m * scale)
            .frame(minHeight: inGame ? 56 * scale : 72)
            .background {
                Plate(card.end == .killed ? .sky : (card.end == .retired ? .harbor : .base))
                LinearGradient(colors: [.black.opacity(0.88), .black.opacity(0.45), .black.opacity(0.93)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .overlay(alignment: .bottom) { Rectangle().fill(PMColor.accent).frame(height: 2) }
            Divider()
            Grid(alignment: .leading, horizontalSpacing: PMSpace.l * scale, verticalSpacing: inGame ? PMSpace.xs * scale : 6) {
                row("Rules", Text("\(Text(Names.ruleset(card.ruleset))) · \(Text(Names.difficulty(card.difficulty)))"))
                row("Galaxy code", Text(verbatim: card.galaxyCode))
                row("Ending", Text(Names.ending(card.end)))
                row("Days", Text(card.days, format: .number).monospacedDigit())
                row("Worth", Text("\(card.worth.formatted()) cr.").monospacedDigit())
                row("Score", Text(verbatim: card.scoreText).monospacedDigit())
                row("Police record", Text(Names.policeRecord(card.policeRecord)))
                row("Reputation", Text(Names.reputation(card.reputation)))
                row("Kills", Text("\(card.totalKills) (pirates \(card.piratesKilled), police \(card.policeKilled), traders \(card.tradersKilled))")
                    .monospacedDigit())
                row("Cash", Text("\(card.cash.formatted()) cr.").monospacedDigit())
                row("Debt", Text("\(card.debt.formatted()) cr.").monospacedDigit())
                if let s = card.stats {
                    // STAT-021: the log-based totals.
                    row("Encounters", Text("won \(s.encountersWon), fled \(s.encountersFled), surrendered \(s.encountersSurrendered)")
                        .monospacedDigit())
                    row("Best trade", Text(verbatim: CareerText.bestTrade(s.bestTrade)))
                    row("Systems visited", Text("\(s.systemsVisited) of \(s.systemCount)").monospacedDigit())
                    row("Parsecs travelled", Text(s.parsecsTravelled, format: .number).monospacedDigit())
                    row("Achievements", Text(s.achievementsUnlocked, format: .number).monospacedDigit())
                }
            }
            let badges = CareerText.badges(card)
            if !badges.isEmpty {
                HStack {
                    ForEach(badges, id: \.self) { badge in
                        Text(verbatim: badge)
                            .scaledFont(.caption, weight: .bold)
                            .padding(.horizontal, PMSpace.s)
                            .padding(.vertical, PMSpace.xs)
                            .overlay(Capsule().strokeBorder(.secondary))
                    }
                }
            }
        }
        .padding(inGame ? PMSpace.l * scale : PMSpace.xl)
        .frame(width: inGame ? nil : 440, alignment: .leading)
    }

    private func row(_ label: LocalizedStringResource, _ value: Text) -> some View {
        GridRow {
            Text(label).foregroundStyle(.readableSecondary)
            value.fontWeight(.medium)  // A11Y-029: short values ("1", codes) stay legible on the light card
        }
    }
}

/// UI-ENC-085: renders the career card as PNG data at scale 2, with no window chrome.
enum CareerCardRenderer {
    static func image(card: CareerCard) -> CGImage? {
        let content = CareerCardView(card: card)
            .background(Color.white)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: content)
        // Drawn straight into a fixed-format bitmap: `cgImage` goes through a rasteriser cache whose output can differ
        // by a unit on some pixels depending on what was drawn before, which made the shared PNG vary between renders.
        let scale: CGFloat = 2
        var result: CGImage?
        renderer.render(rasterizationScale: scale) { size, draw in
            let width = Int((size.width * scale).rounded()), height = Int((size.height * scale).rounded())
            guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.scaleBy(x: scale, y: scale)
            draw(context)
            result = context.makeImage()
        }
        return result
    }

    static func png(card: CareerCard) -> Data? {
        guard let image = image(card: card) else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}

/// UI-ENC-085: the `Transferable` PNG behind the Share button. The image is rendered when the share is performed.
nonisolated struct CareerCardImage: Transferable, Sendable {
    let card: CareerCard

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            guard let data = await MainActor.run(body: { CareerCardRenderer.png(card: item.card) }) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }
        .suggestedFileName("Parsec Merchant Career.png")
    }
}
