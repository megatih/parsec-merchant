# Parsec Merchant

A single-player space trading game for **Apple silicon Macs running macOS 27 or later**. Start with a small ship, follow a good price across the galaxy and try to earn enough to retire on your own moon.

**[Download 3.0.1 for Mac](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.dmg)** · [ZIP](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.zip) · [All releases and checksums](https://github.com/megatih/parsec-merchant/releases/latest) · [What changed](CHANGELOG.md)

![A ship at the Kaylon landing bay with shortcuts to trade, ship services and crew](docs/screenshots/flight-port.png)

## Install

You need an **Apple silicon Mac with macOS 27 or later**. The download contains the game and all its artwork. Xcode is only needed to build from source.

1. Download the [disk image](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.dmg) and [DMG checksum](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.dmg.sha256) to Downloads.
2. Open Terminal and run the following commands. Check that the result ends in `OK`. If verification fails, stop and download both files again from the same release.

   ```sh
   cd ~/Downloads
   shasum -a 256 -c Parsec-Merchant-3.0.1.dmg.sha256
   ```

3. Open the DMG, drag **Parsec Merchant** to **Applications** and eject the disk image.
4. Open **Parsec Merchant** from Applications. Choose **Quick Start** to play, or **New Game** to pick a ruleset, skills and galaxy.

**ZIP option** — Download the [ZIP](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.zip) and [ZIP checksum](https://github.com/megatih/parsec-merchant/releases/download/v3.0.1/Parsec-Merchant-3.0.1.zip.sha256). Run `shasum -a 256 -c Parsec-Merchant-3.0.1.zip.sha256` in the download folder. After an `OK` result, double-click the ZIP and move the app to Applications. Both packages contain the same app.

**First launch** — This sandboxed build uses an ad-hoc signature. It has no Developer ID signature or Apple notarization. The checksum verifies the downloaded bytes. macOS may still block the app. If you trust the source and macOS cannot verify the developer, try opening the app once, then follow [Apple’s first-open guidance](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**. Keep system protections enabled. Stop if macOS reports damage or malware.

**Upgrading from 2.x or 3.0.0** — Export a backup of any careers you want to keep, quit the previous version, and replace the app in Applications. Open your existing slot from Welcome. The save format and Release storage location are unchanged. Debug builds use separate storage.

## New in 3.0.1

Both moon victories, retirement and death now show the result beside your career record, with all five actions visible at once. At standard text size the whole summary fits in the smallest supported window, **1200 × 680 points**. Choose **Show Logbook** to revisit your trip and **Back to Summary** to return.

The Galactic Chart keeps **Clear** and **Warp** visible with a plotted route and legend. In Commander Status, **Show Statistics** opens the three Logbook charts. Ship purchases keep the preview, final cost and buttons visible while you scroll long transfer lists.

## Your first trip

On the **Bridge**, pick a nearby target and compare its prices with the local market. Choose a quantity, buy cargo, check fuel and warp. The arrival summary at the top opens the trip report. Sell your cargo, fill the tank and look for your next route.

![Bridge with local prices, hold quantities, short-range chart and selected destination](docs/screenshots/readme-bridge-dark.png)

Visit **Port** to inspect freight, turn your ship around in 3D, compare hulls or hire crew. In flight, switch between cockpit, exterior and automatic camera views. The **Galactic Chart** plans longer routes. The **Logbook** tracks trades, encounters, career statistics and 36 achievements.

| Ruleset | How it plays |
| --- | --- |
| **Modern** | The default. Windows rules with fixes for exploits and calculation errors. |
| **Windows 2.01** | Preserves the Windows version’s behavior, including its quirks. |
| **Original Palm 1.2.2** | 120 systems and 37 special events, with Palm policing, newspapers and scoring. |

Saves, autosaves and rotating backups stay on your Mac. You can import or export a career and choose Ironman when starting one. Play works offline. Optional Apple Intelligence log entries use the on-device model where available, with templates as a fallback. The game supports VoiceOver, adjustable text size, Reduce Motion and increased contrast.

## Screenshots

| Cockpit view | Exterior view |
| --- | --- |
| ![A pirate Bumblebee viewed through the canopy](docs/screenshots/flight-cockpit.png) | ![Both ships in the same encounter](docs/screenshots/flight-exterior.png) |
| **Shipyard** | **Hull inspection** |
| ![Compare a Flea with the current Gnat](docs/screenshots/flight-hangar.png) | ![Expanded 3D view of the commander’s ship](docs/screenshots/fleet-inspection.png) |
| **Cargo hold** | **Personnel** |
| ![Inspecting a shipment of ore](docs/screenshots/flight-cargo.png) | ![Commander and prospective crew member](docs/screenshots/readme-personnel.png) |
| **Galactic Chart** | **Arrival report** |
| ![Plotting a route to Esmee](docs/screenshots/readme-galaxy.png) | ![Reading the outcome of a pirate encounter](docs/screenshots/readme-arrival.png) |

| Commander Status | Retirement |
| --- | --- |
| ![Commander, ship, finances, crew, cargo and quests in a single window](docs/screenshots/readme-status.png) | ![Retirement with the full career summary and five actions](docs/screenshots/readme-gameover.png) |

<details>
<summary>Other endings · contains spoilers</summary>

These three screenshots use test careers to show the smallest window. They display **Cheats used** because the game skips straight to the ending and excludes the score from the leaderboard.

| Moon victory | Moon victory with Ziyal |
| --- | --- |
| ![A landing pad on the commander’s moon](docs/screenshots/readme-moon.png) | ![Two ships at the moon base](docs/screenshots/readme-moon-ziyal.png) |

![The destroyed ship and career record](docs/screenshots/readme-killed.png)

</details>

[More screenshots](docs/screenshots) · [Window layout checks](docs/design/WindowFit.md) · [How the ships and environments are made](docs/design/FlightArt.md)

## Keyboard shortcuts

| Keys | Action |
| --- | --- |
| ⌘1 … ⌘9 | Bridge, Shipyard, Equipment, Personnel, Bank, Commander Status, Quests, Galactic Chart, Logbook |
| ⌥⌘O | Options |
| ⌘[ / ⌘] | Previous / next target |
| B / S · ⇧B / ⇧S | Buy / sell the selected good · buy maximum / sell all of that good |
| ⌥⌘S | Sell all cargo |
| ⇧⌘F / ⇧⌘R | Fill tank / repair hull |
| ⌥⌘P | Visit port |
| ⌘J | Warp |
| ⌥⌘V | Change flight camera |
| ⇧⌘M / ⇧⌘N | Open a separate chart / read the newspaper |
| ⌘F | Find a system or search the Logbook |
| Esc | Close the topmost sheet or overlay, or return to the Bridge |

See **Help → Keyboard Shortcuts** for the full list.

## Build from source

Use **Xcode 27.2 or later** with the macOS 27 SDK on Apple silicon. The app uses a local Swift package. No Apple developer account or third-party runtime is required.

```sh
git clone --branch v3.0.1 https://github.com/megatih/parsec-merchant.git
cd parsec-merchant
xcodebuild -project SpaceTraderMac.xcodeproj -scheme SpaceTraderMac \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DD SWIFT_TREAT_WARNINGS_AS_ERRORS=YES clean build
open "build/DD/Build/Products/Debug/Parsec Merchant.app"
```

In Xcode, open `SpaceTraderMac.xcodeproj`, select the **SpaceTraderMac** scheme and **My Mac**, then press **⌘R**. The commands above check out the release tag. Use `git switch main` to follow development.

### Test and package

For project checks, install [SwiftLint](https://github.com/realm/SwiftLint). For packaging, install [uv](https://docs.astral.sh/uv/), which runs the pinned version of dmgbuild. Run these commands from the project root.

```sh
scripts/verify.sh
scripts/release.sh
```

The release script archives the arm64 app with the hardened runtime, builds the disk image and ZIP, verifies both installed copies and writes the packages and matching SHA-256 files to `dist/`. The local build requires no GitHub login. See the [release procedure](CONTRIBUTING.md#release-process) for UI checks and publication.

The rules engine, persistence, audio and simulation tools live in [ParsecKit](Packages/ParsecKit). The [Mac app](SpaceTraderMac) uses SwiftUI, AppKit and Metal. See the [contributor guide](CONTRIBUTING.md) for tests and packaging, the [specifications](docs/specs) for gameplay rules and the [QA report](docs/QA-REPORT.md) for release checks and remaining manual coverage.

## Credits and license

Based on **Space Trader** by Pieter Spronck, with additional coding by Sam Anderson and Samuel Goldstein, and **Space Trader for Windows 2.01** by Jay French and David Pierron. See [the full credits](CREDITS.md) and the About window.

The game combines original ImageGen artwork, Blender models, Metal rendering and procedural planets, icons and sound. It uses no original Space Trader images. This project is unaffiliated with HermitWorks Entertainment.

Free software under the [GNU General Public License, version 2 or later](LICENSE).
