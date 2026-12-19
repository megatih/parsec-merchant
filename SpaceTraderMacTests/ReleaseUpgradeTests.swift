// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation
import ParsecEngine
import ParsecInsights
import ParsecPersistence
import Testing
@testable import ParsecMerchant

@MainActor
struct ReleaseUpgradeTests {
    @Test("SAV-015 LOG-004 an existing 2.0 or 3.0 slot reopens and saves with its journal in the new app",
          arguments: RulesetID.allCases, ["2.0.0", "3.0.0"])
    func upgrade(_ ruleset: RulesetID, from version: String) throws {
        // The immutable v1 fixtures and SlotStore are shared with the v2.0.0 and v3.0.0 tags.
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Packages/ParsecKit/Tests/Fixtures/saves/v1")
        let data = try Data(contentsOf: fixtures.appendingPathComponent("\(ruleset.rawValue).parsecsave"))
        let original = try SaveCodec.decode(data)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let journal = try encoder.encode(original.journal)
        let slot = SlotStore.newSlotID()
        let old = SlotStore(root: root, appVersion: version)
        _ = try old.save(original.state, journal: original.journal, slot: slot, gameID: original.gameID)
        let upgraded = SlotStore(root: root, appVersion: AppPaths.appVersion)
        let loaded = try upgraded.load(slot: slot)
        #expect(loaded.appVersion == version)
        #expect(loaded.state == original.state)
        #expect(try encoder.encode(loaded.journal) == journal)
        _ = try upgraded.save(loaded.state, journal: loaded.journal, slot: slot, gameID: loaded.gameID)
        let saved = try upgraded.load(slot: slot)
        #expect(saved.appVersion == AppPaths.appVersion)
        #expect(saved.state == original.state)
        #expect(saved.gameID == original.gameID)
        #expect(try encoder.encode(saved.journal) == journal)
        #expect(saved.generation > loaded.generation)
    }

    @Test("Debug sessions have a separate sandbox from the installed game")
    func separateProfiles() {
        #if DEBUG
        #expect(Bundle.main.bundleIdentifier == "io.github.megatih.ParsecMerchant.debug")
        #else
        #expect(Bundle.main.bundleIdentifier == "io.github.megatih.ParsecMerchant")
        #endif
    }
}
