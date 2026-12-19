# Contributing to Parsec Merchant

For a bug report, include your game version, macOS version, ruleset, difficulty, galaxy code or seed if available, and the shortest steps that reproduce it. Describe the expected outcome and what happened. Check saved games and screenshots for names or other private details before sharing them.

## Development

Use Apple silicon, macOS 27 or newer, and Xcode 27.2 or newer. Select the full Xcode installation for command-line builds. Follow the [build instructions](README.md#build-from-source). Install SwiftLint for verification. Distribution also uses `uv` to run a pinned version of `dmgbuild`. GitHub publication requires the authenticated `gh` CLI.

- [ParsecKit](Packages/ParsecKit) holds the deterministic engine, ruleset data, saves, insights, artwork, audio and simulator. Keep game rules independent of SwiftUI and AppKit.
- [SpaceTraderMac](SpaceTraderMac) owns the UI, session and Metal renderer. Use the shared design tokens, keyboard commands and accessibility identifiers. Keep player-facing text in the localization workflow and update [Help](SpaceTraderMac/Resources/Help).
- Read the relevant [specification](docs/specs), [design notes](docs/design) and [decision records](docs/adr). Include the applicable requirement IDs in tests. Keep the original rulesets, save format, deterministic fixtures and planet rendering intact when changing presentation.
- For art changes, follow the [asset guide](docs/design/FlightArt.md). Review provenance, hashes, credits and license before adding any asset. Keep `CREDITS.md` and `LICENSE` identical to the copies in `SpaceTraderMac/Resources/Legal`. Add a GPL-2.0-or-later SPDX header to new Swift sources.

Keep build outputs, personal signing settings, local source references, test captures and credentials out of commits. Only the curated public gallery belongs in `docs/screenshots/`. Historical UI evidence remains in the [1.0.0](https://github.com/megatih/parsec-merchant/tree/v1.0.0/docs/screenshots/qa), [1.1.0](https://github.com/megatih/parsec-merchant/tree/v1.1.0/docs/screenshots/qa) and [2.0.0](https://github.com/megatih/parsec-merchant/tree/v2.0.0/docs/screenshots/qa) tags. The optional original Windows source comparison uses `PM_CSHARP_SOURCE`. Do not add the reference tree to the repository.

## Tests and screenshots

Clone with tags. The protection checks compare gameplay code and fixtures against the original release tags. UI automation opens and controls windows on the current desktop. Keep the Mac awake and unlocked and allow XCTest to run without competing input. Debug uses a separate bundle identifier. UI tests reset Debug state, so export any development careers you want to keep beforehand.

| Command | Coverage |
| --- | --- |
| `swift test --package-path Packages/ParsecKit` | Swift package tests |
| `scripts/verify.sh --quick` | Fast package, lint and protection checks |
| `scripts/verify.sh` | Coverage, fuzzing, hosted tests, upgrade fixtures, localization, spec tracing, artwork, licensing and icon validation |
| `scripts/verify.sh --ui` | Adds UI flows, accessibility audits, large text, keyboard, pointer and pseudo-localization checks |
| `PM_EXPORT_SCREENSHOTS=1 scripts/export-screenshots.sh` | Recreates the public screenshots from XCTest attachments |
| `PM_EXPORT_SCREENSHOTS=1 scripts/export-screenshots.sh --manual` | Runs the additional review capture tests locally |
| `scripts/final-check.sh --benchmarks` | Simulated careers, trading bot and engine, audio and map budgets |

The [window layout checks](docs/design/WindowFit.md) cover the Bridge size matrix, both moon victories, retirement, death, and sheet and chart bounds. The manual screenshot export includes two 54-screen walks. The README export captures the three additional endings with Debug scenarios and retirement through the game. Keep generated screenshots free of account names, real saves and desktop content.

The Full Keyboard Access check needs keyboard navigation enabled in System Settings. With Apple Intelligence already available, use `TEST_RUNNER_PM_LLM_QA=1 scripts/verify.sh --ui` to exercise on-device log generation and reload. The standard suite skips opt-in captures and model-dependent tests. Xcode's hosted process may log system Shortcuts registry connection messages (Cocoa 4097). The diagnostic report counts those separately from compiler, linker and XCTest issues.

Review `build/logs`, `build/results` and the screenshots. Review every diff, including untracked assets, before committing. Run `git diff --cached --check`, then recheck `scripts/license-check.sh` with new files staged. Explain the change, test results, remaining manual checks and any save compatibility impact in the pull request. Include screenshots for visible changes.

## Release process

1. Update `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` together across the Xcode targets. Update the README links, changelog, Help, QA report and `docs/releases/vX.Y.Z.md`. Check upgrades from the prior version. Refresh the gallery and inspect it for clipping, private information and stale UI.
2. Build Debug from a clean checkout. Run `scripts/final-check.sh` for the full suite, simulations, benchmarks and packaging. Run the [manual checklist](docs/QA-HANDCHECKS.md) as applicable and record outstanding coverage in [the QA report](docs/QA-REPORT.md). If running the stages separately, use `scripts/verify.sh --ui`, `scripts/final-check.sh --benchmarks` and `scripts/release.sh`.
3. Package the reviewed clean commit. The release script makes a fresh Xcode archive in `build/release`, checks diagnostics and signatures, and builds the ad-hoc signed arm64 app into a DMG and ZIP. It checks both copies, including resources, entitlements and a temporary save/load round trip. Run `scripts/distribution/check-packages.sh` to repeat the checks. Only the versioned files and checksums in `dist/` go on GitHub. Keep the archive, local receipt and debug symbols private.
4. After review, create an annotated `vX.Y.Z` tag on the checked commit and push main and the tag together. Run `scripts/release.sh --publish` from that same clean checkout. It verifies the remote revisions and local receipt, creates a draft, checks the downloaded files byte for byte, promotes the release to Latest, then verifies the public downloads. A failed draft check leaves the release unpublished for inspection.
5. Repeat `scripts/final-check.sh --published` to check the published assets against the local copies. Test a quarantined download on a separate Mac when available. Keep ad-hoc signing and the first-open instructions visible until a Developer ID signed, notarized build is available.
