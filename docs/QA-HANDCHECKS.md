# Manual checks for Parsec Merchant 3.0.1

Use the [installation instructions](../README.md#install) and a separate test account or Mac. Record the build, macOS version, display size, ruleset and outcome for each check in [the QA report](QA-REPORT.md). Restore any system settings you change. These checks supplement the automated suite and the [redesign roadmap](design/Parsec-Merchant-Roadmap.md).

## Installation and upgrades

- Download the DMG and its checksum in a browser on another Mac. Verify the checksum, open the image, inspect the Finder layout and drag the app to Applications. Eject, open the app and verify the first-open instructions. Repeat with the ZIP. Check the icon and About window.
- In a disposable account, export a backup and quit 2.0.0 or 3.0.0 with a normal career and an Ironman career. Replace the app. Confirm slots, autosaves, scores, journals, achievements and settings survive. Check import, export and backup recovery using copies.
- Play a complete graphical career under each ruleset. Exercise all four endings, including standard and custom ships where supported. Review the final score, Logbook, achievements, high scores and the return to the welcome screen.

## Window layout

- At standard text size, resize from 1440 × 860 to 1200 × 680. Check both moon endings, death and retirement. Look for the scene, result, score, badges, career totals and all five actions together without scrolling. Open the Logbook and return. Compare a shared PNG with the career values.
- Check **Clear** and **Warp** with the legend and a long route open. Shrink the separate chart to 640 × 480 and pan the map. Review the statistics charts with both profit and loss, and inspect a ship purchase with a long list of transfers.
- Repeat with larger text. Verify that offscreen list entries can be reached and the actions remain accessible. See [automated coverage](design/WindowFit.md).

## Flight, rendering and performance

- Compare the Bridge, local port, ore and ship inspection at minimum and large sizes. Inspect the 17 hull variants, equipment placement, crew portraits, rotating planets, camera changes, impacts, end scenes and Reduce Motion stills.
- During a long session repeat trips, encounters and ship changes. Record frame pacing, memory, idle CPU and power use. The engine and map benchmarks measure different workloads.
- For the ART-052 spot check on a quiet test Mac, pass the path to a disposable copy of the Release app to `scripts/idle-cpu.sh`. It needs Accessibility permission for System Events. Verify that Quick Start reached a docked Bridge and record both 10-second samples against the 5% budget.

## Accessibility and input

- **A11Y-013 / A11Y-015** — With VoiceOver, open New Game, cancel it and verify focus returns. Warp, listen for the arrival summary and confirm it does not interrupt navigation. Inspect headings, tables, links, landmarks and the cargo, map, quest and log rotors. Verify camera mode, ship inspection controls and status changes are announced.
- **A11Y-020 / A11Y-027** — Try the largest supported text size, light and dark system appearances, Increase Contrast, Reduce Transparency, Reduce Motion and Differentiate Without Color. Inspect readability at the smallest supported window and on an external display.
- **UI-KEYS-016** — Use Full Keyboard Access, navigate the dock, trade, search the chart and switch cameras. Repeat punctuation shortcuts on German and French keyboard layouts. Check the menu key equivalents.
- **UI-PTR-018** — On compatible hardware or Sidecar, complete a trade, pan and zoom the chart, open a context menu, inspect the ship, drag an item to an equipment slot and respond to an encounter without a keyboard.
- **ART-058** — Inspect the icon at 16 px in Finder and in the Dock using default, dark, tinted and clear styles.

## Audio and optional features

- **AUD-052** — Enable sound and music. Trade, warp, open the paper and change audio output during play. Listen for dropped or delayed cues. Check mute on inactivity and haptics where available.
- **LLM-031** — With a supported model and language, enable on-device log writing. Test model unavailability and the template fallback. Check that the career continues offline.

Earlier hand checks and their supporting screenshots are preserved with [1.0.0](https://github.com/megatih/parsec-merchant/tree/v1.0.0/docs), [1.1.0](https://github.com/megatih/parsec-merchant/tree/v1.1.0/docs) and [2.0.0](https://github.com/megatih/parsec-merchant/tree/v2.0.0/docs).
