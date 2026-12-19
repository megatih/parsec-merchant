// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecEngine
import SwiftUI

/// UI-ENC-092 / CHEAT-038: lists every ALR row and every special-event narrative page; choosing one previews that
/// presentation with fixture values. Nothing here sends a command.
struct DeveloperTesterSheet: View {
    @Environment(GameSession.self) private var session
    @State private var selection: DeveloperTester.Item?

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                list
                    .frame(minWidth: 260, idealWidth: 280)
                preview
                    .background { Plate(.sky).overlay(PMColor.space.opacity(0.68)) }
                    .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            HStack {
                Text("Previews only: the game is not changed.")
                    .pmFont(.caption)
                    .foregroundStyle(PMColor.textSecondary)
                Spacer()
                Button("Close") { session.dismissPresentation() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(PMButtonStyle(kind: .primary))
                    .accessibilityIdentifier(AXID.DevTester.close)
            }
            .padding(PMSpace.m)
        }
        .frame(width: 720, height: 520)
        // UI-KEYS-021: Esc and ⌘. press the only button.
        .sheetEscape { session.dismissPresentation() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.DevTester.sheet)
    }

    private var list: some View {
        List(selection: $selection) {
            SwiftUI.Section("Alerts (ALR)") {
                ForEach(ALRCatalog.rows, id: \.number) { row in
                    HStack {
                        Text(verbatim: "\(row.number)").monospacedDigit().foregroundStyle(PMColor.textSecondary)
                        Text(verbatim: row.alertType)
                    }
                    .tag(DeveloperTester.Item.alr(row.number))
                    .accessibilityIdentifier(AXID.DevTester.alr(row.number))
                }
            }
            SwiftUI.Section("Special events") {
                ForEach(SpecialEventType.allCases, id: \.self) { type in
                    Text(SpecialEventText.title(type))
                        .tag(DeveloperTester.Item.narrative(type))
                        .accessibilityIdentifier(AXID.DevTester.narrative(type))
                }
            }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let sample = currentSample {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: sample.surface)
                    .font(.caption.smallCaps())
                    .foregroundStyle(PMColor.textSecondary)
                Text(verbatim: sample.title)
                    .pmFont(.title)
                ScrollView {
                    Text(verbatim: sample.message)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !sample.buttons.isEmpty {
                    HStack {
                        Spacer()
                        ForEach(Array(sample.buttons.enumerated()), id: \.offset) { index, label in
                            Text(verbatim: label)
                                .padding(.horizontal, PMSpace.m)
                                .padding(.vertical, PMSpace.xs)
                                .background(.quaternary, in: Capsule())
                                .foregroundStyle(index == 0 && sample.isDestructive ? PMColor.loss : PMColor.textPrimary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(PMSpace.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ContentUnavailableView("Choose an alert or a special event", systemImage: "rectangle.on.rectangle")
        }
    }

    private var currentSample: TesterSample? {
        guard let selection, let state = session.state else { return nil }
        switch selection {
        case let .alr(number):
            guard let row = ALRCatalog.rows.first(where: { $0.number == number }) else { return nil }
            return ALRCatalog.sample(for: row, state: state, session: session)
        case let .narrative(type):
            return ALRCatalog.narrativeSample(type)
        }
    }
}
