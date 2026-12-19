// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

/// A close inspection of a crate. Uses the exact same quote and restrictions as the trading table.
struct CargoInspection: View {
    @Environment(GameSession.self) private var session
    @Environment(\.pmScale) private var scale
    let model: BridgeCargoModel
    @Binding var good: TradeItemType

    var body: some View {
        HStack(spacing: PMSpace.l * scale) {
            if let row = model.rows.first(where: { $0.item == good }) {
                Plate(.cargo, good.rawValue)
                    .frame(width: 210 * scale, height: 210 * scale)
                    .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel))
                VStack(alignment: .leading, spacing: PMSpace.s * scale) {
                    HStack {
                        Text(Names.item(good)).pmFont(.title)
                        if row.market.isIllegal {
                            Label("Illegal", systemImage: "exclamationmark.triangle.fill").foregroundStyle(PMColor.caution)
                        }
                        Spacer()
                        PMButton(title: "Trade", systemImage: "arrow.left.arrow.right", help: "Trade this good on the Bridge",
                                 identifier: "hold.trade") {
                            session.marketSelection = good
                            trade()
                        }
                    }
                    PMInfoRow("In hold", value: row.market.row.held.formatted())
                    PMInfoRow("Stock", value: row.market.row.stock.formatted())
                    PMInfoRow("Buy", value: price(row.market.buyPrice))
                    PMInfoRow("Sell", value: price(row.market.sellPrice))
                    if let name = model.targetName {
                        PMInfoRow(label: "Target") {
                            Text(verbatim: "\(name)   \(price(row.targetPrice))")
                        }
                    }
                    HStack(spacing: 4 * scale) {
                        ForEach(model.rows) { other in
                            Button { good = other.item } label: {
                                Plate(.cargo, other.item.rawValue)
                                    .frame(width: 38 * scale, height: 38 * scale)
                                    .overlay { Rectangle().strokeBorder(good == other.item ? PMColor.accent : PMColor.strongLine) }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityLabel(Text(Names.item(other.item)))
                            .accessibilityAddTraits(good == other.item ? .isSelected : [])
                            .help(Text(Names.item(other.item)))
                            .accessibilityIdentifier("hold.item.\(other.item.rawValue)")
                        }
                    }
                }
            }
        }
        .foregroundStyle(PMColor.textPrimary)
        .padding(PMSpace.m * scale)
        .background { InstrumentBacking() }
    }

    let trade: () -> Void

    private func price(_ value: Int?) -> String {
        guard let value else { return "—" }
        return String(localized: "\(value.formatted()) cr.")
    }
}
