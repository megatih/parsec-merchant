// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecArt
import Foundation
import ParsecEngine
import SwiftUI

/// The About window's facts (UI-SHELL-106, CREDITS.md).
nonisolated enum AboutContent {
    struct Credit: Identifiable, Equatable {
        /// The identifier qualifier (`about.link.<id>`).
        var id: String
        /// Proper names (data); `names` joins two of them in a localized sentence.
        var people: [String]
        var role: LocalizedStringResource
        var url: URL?

        var names: String {
            people.count == 2 ? String(localized: "\(people[0]) and \(people[1])") : people.joined(separator: ", ")
        }

        static func == (a: Credit, b: Credit) -> Bool { a.id == b.id && a.people == b.people && a.url == b.url }
    }

    static let credits: [Credit] = [
        Credit(id: "spronck", people: ["Pieter Spronck"], role: "Design and original code of Space Trader for Palm OS",
               url: URL(string: "https://www.spronck.net/spacetrader/")),
        Credit(id: "andersonGoldstein", people: ["Sam Anderson", "Samuel Goldstein"], role: "Additional coding (Palm OS)", url: nil),
        Credit(id: "lee", people: ["Matt Lee"], role: "DopeWars, from which parts of the original trading code were derived", url: nil),
        Credit(id: "french", people: ["Jay French"], role: "Space Trader for Windows 2.01 (C# port)",
               url: URL(string: "https://github.com/SpaceTraderGame/SpaceTrader-Windows")),
        Credit(id: "pierron", people: ["David Pierron"], role: "Additional coding (Windows)", url: nil),
    ]

    static let basedOn: LocalizedStringResource = "Based on Space Trader by Pieter Spronck."
    static let gplNotice: LocalizedStringResource = """
        Parsec Merchant is free software under the GNU General Public License, version 2 or later. \
        It comes with ABSOLUTELY NO WARRANTY.
        """
    static let artworkNote: LocalizedStringResource = """
        Blender models and ImageGen art accompany the procedural planets, effects and sound. No original Space Trader pictures are used.
        """
    static let trademarkNote: LocalizedStringResource = """
        “Space Trader” is used only to credit the original work. Parsec Merchant is not affiliated with HermitWorks \
        Entertainment or any owner of that name.
        """

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    static var engineVersion: String { ParsecEngineInfo.version }

    /// The bundled resource text (LICENSE as `License.txt`, CREDITS.md as `Credits.md`; UI-SHELL-107).
    static func bundledText(_ name: String, _ ext: String, bundle: Bundle = .main) -> String {
        let url = bundle.url(forResource: name, withExtension: ext)
            ?? bundle.url(forResource: name, withExtension: ext, subdirectory: "Legal")
        return url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }

    static var licenseText: String { bundledText("License", "txt") }
}

/// About Parsec Merchant (UI-SHELL-106). Contains no original Space Trader image.
struct AboutView: View {
    @Environment(\.openURL) private var openURL
    @State private var showsLicense = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading) {
                        Text("Parsec Merchant")
                            .font(PMFont.compactLogotype)
                            .foregroundStyle(PMColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text("Version \(AboutContent.appVersion) (\(AboutContent.build)) · Engine \(AboutContent.engineVersion)")
                            .foregroundStyle(.readableSecondary)
                            .monospacedDigit()
                    }
                }
                .padding(PMSpace.l)
                .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
                .environment(\.colorScheme, .dark)
                .background {
                    Plate(.harbor)
                    LinearGradient(colors: [PMColor.space.opacity(0.94), PMColor.space.opacity(0.66), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                }
                Text(AboutContent.basedOn).scaledFont(.headline)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(AboutContent.credits) { credit in
                        VStack(alignment: .leading, spacing: 2) {
                            if let url = credit.url {
                                Button { openURL(url) } label: { Text(verbatim: credit.names).bold() }
                                    .buttonStyle(.link)
                                    .accessibilityIdentifier(AXID.About.link(credit.id))
                            } else {
                                Text(verbatim: credit.names).bold()
                                    .accessibilityIdentifier(AXID.About.link(credit.id))
                            }
                            Text(credit.role).scaledFont(.callout).foregroundStyle(.readableSecondary)
                        }
                    }
                }
                Divider()
                Text(AboutContent.gplNotice).lineSpacing(3)
                Text(AboutContent.artworkNote).scaledFont(.callout).foregroundStyle(.readableSecondary)
                Text(AboutContent.trademarkNote).scaledFont(.callout).foregroundStyle(.readableSecondary).lineSpacing(3)
                HStack {
                    Button("View License") { showsLicense = true }
                        .accessibilityIdentifier(AXID.About.license)
                    Button("GitHub Project") { openURL(MenuCatalog.githubURL) }
                        .accessibilityIdentifier(AXID.About.github)
                }
            }
            .padding(PMSpace.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 520, height: 600)
        // A11Y-029: an opaque window background (the hidden title bar would otherwise let the desktop tint the text).
        .containerBackground(Color(nsColor: .windowBackgroundColor), for: .window)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.About.window)
        .sheet(isPresented: $showsLicense) {
            LicenseSheet()
                .buttonStyle(PointerButtonStyle())  // UI-PTR-002
        }
        .modifier(AppTextSize())
    }
}

/// The bundled GPL text in a scrolling sheet.
struct LicenseSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            ScrollView {
                Text(verbatim: AboutContent.licenseText)
                    .scaledFont(.body, design: .monospaced)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button("Done") { dismiss() }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier(AXID.About.licenseClose)
        }
        .padding(PMSpace.xl)
        .frame(width: 488, height: 520)
        // UI-KEYS-021: Esc and ⌘. press the only button.
        .sheetEscape { dismiss() }
    }
}
