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

    // The split view measures its children while AppKit is populating table rows.
    // A lazy stack keeps the large preview catalog scrollable without re-entering a table delegate.
    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PMSpace.xs) {
                    Text("Alerts (ALR)").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(ALRCatalog.rows, id: \.number) { row in
                        entry(.alr(row.number), identifier: AXID.DevTester.alr(row.number)) {
                            HStack {
                                Text(verbatim: "\(row.number)").monospacedDigit().foregroundStyle(PMColor.textSecondary)
                                Text(verbatim: row.alertType)
                            }
                        }
                    }
                    Text("Special events").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(SpecialEventType.allCases, id: \.self) { type in
                        entry(.narrative(type), identifier: AXID.DevTester.narrative(type)) {
                            Text(SpecialEventText.title(type))
                        }
                    }
                }
                .padding(PMSpace.s)
            }
            .onMoveCommand { direction in
                guard direction == .up || direction == .down else { return }
                let items = DeveloperTester.items
                let index = selection.flatMap { items.firstIndex(of: $0) } ?? -1
                let next = min(items.count - 1, max(0, index + (direction == .down ? 1 : -1)))
                selection = items[next]
                proxy.scrollTo(items[next])
            }
        }
    }

    private func entry(_ item: DeveloperTester.Item, identifier: String, @ViewBuilder label: () -> some View) -> some View {
        Button { selection = item } label: {
            label()
                .padding(.horizontal, PMSpace.s)
                .frame(maxWidth: .infinity, minHeight: PointerTarget.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(selection == item ? PMColor.panelInset : Color.clear, in: RoundedRectangle(cornerRadius: PMRadius.control))
        .accessibilityAddTraits(selection == item ? .isSelected : [])
        .accessibilityIdentifier(identifier)
        .id(item)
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
