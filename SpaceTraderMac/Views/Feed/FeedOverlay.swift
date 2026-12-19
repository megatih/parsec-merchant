// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

/// UI-SHELL-044 / UI-ENC-065: the feed overlay (an overlay, never a popover): "Day N · <system>" groups, collapsed
/// combat rounds and category symbols, and "Show Logbook" (LOG-035).
struct FeedOverlay: View {
    let groups: [FeedGroup]
    let state: GameState
    /// LOG-035: disabled while the encounter lock applies.
    var showLogbookEnabled = true
    var showLogbook: () -> Void = {}
    let dismiss: () -> Void
    @Environment(\.accessibilityPreferences) private var a11yPrefs
    @Environment(\.textScale) private var textScale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Recent Events").pmFont(.valueLarge)
                Spacer()
                Button("Show Logbook") {
                    dismiss()
                    showLogbook()
                }
                .disabled(!showLogbookEnabled)
                .help(showLogbookEnabled ? Text(verbatim: "") : Text("The Logbook opens once you are docked."))  // UI-KEYS-035
                .accessibilityIdentifier(AXID.LogbookLinks.feedShowLogbook)
                // UI-KEYS-018: Esc reaches this through the main window's router (level 7).
                Button("Close", action: dismiss)
                    .accessibilityIdentifier(AXID.Status.feedClose)
            }
            .padding(PMSpace.m)
            .background(PMColor.panelInset)
            Divider()
            ScrollView {
                AccessibleLazyVStack(label: "Recent Events") {
                    ForEach(groups) { group in
                        Text("Day \(group.day) · \(Names.system(group.systemIndex, in: state))")
                            .pmFont(.caption)
                            .foregroundStyle(PMColor.textSecondary)
                            .padding(.top, PMSpace.xs)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier(AXID.Feed.group(day: group.day, systemIndex: group.systemIndex))
                        ForEach(group.rows) { row in
                            switch row {
                            case let .item(item):
                                FeedRow(entry: item.entry, state: state)
                            case let .rounds(items, opponent):
                                RoundsRow(items: items, opponent: opponent, state: state)
                            }
                        }
                    }
                }
                .padding(PMSpace.m)
            }
        }
        .frame(width: 480 * min(max(textScale, 1), 1.3), height: 280)  // A11Y-026: wider at large Text Sizes
        // A11Y-019/029: opaque, so the Bridge art behind the list never shows through its lines. The shadow belongs to
        // the card's shape only: on the whole view it would put a dark halo around every line of text.
        .background {
            RoundedRectangle(cornerRadius: PMRadius.panel)
                .fill(PMColor.panelRaised)
                .shadow(radius: 6)
        }
        .contrastCardBorder(ContrastStyle.make(prefs: a11yPrefs))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Status.feedList)
    }
}

/// One feed line with its category symbol; warnings add a symbol, critical rows are bold with an exclamation symbol.
struct FeedRow: View {
    @Environment(\.textScale) private var textScale
    let entry: FeedItem.Entry
    let state: GameState

    var body: some View {
        let style = FeedStyle.classify(entry)
        HStack(alignment: .firstTextBaseline, spacing: 14) {  // room between the symbol and the text (A11Y-029)
            Image(systemName: style.symbol)
                .foregroundStyle(PMColor.textSecondary)
                .frame(width: 16 * textScale)  // A11Y-026: the symbol grows with the text
                .accessibilityHidden(true)
            if let badge = style.severity.badgeSymbol {
                Image(systemName: badge)
                    .foregroundStyle(style.severity == .critical ? PMColor.loss : PMColor.caution)
                    .accessibilityLabel(style.severity == .critical ? Text("Critical") : Text("Warning"))
            }
            Text(verbatim: FeedText.text(for: entry, state: state))
                .fontWeight(style.severity == .critical ? .bold : .regular)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Consecutive combat rounds of one encounter: "N rounds against the <ship>", expandable (UI-ENC-065).
private struct RoundsRow: View {
    @Environment(\.textScale) private var textScale
    let items: [FeedItem]
    let opponent: ShipType?
    let state: GameState
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            ForEach(items) { item in
                FeedRow(entry: item.entry, state: state)
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: FeedCategory.combat.symbol).foregroundStyle(PMColor.textSecondary).frame(width: 16 * textScale)
                if let opponent {
                    Text("\(items.count) rounds against the \(String(localized: Names.ship(opponent)))")
                } else {
                    Text("\(items.count) combat rounds")
                }
            }
        }
        .accessibilityIdentifier(AXID.Feed.rounds(items.first?.id ?? 0))
    }
}
