# Parsec Merchant

A single-player space trading game for **Apple silicon Macs running macOS 27 or later**. Start with a small ship, follow a good price across the galaxy and try to earn enough to retire on your own moon.

**[Download 3.0.0 for Mac](https://github.com/megatih/parsec-merchant/releases/download/v3.0.0/Parsec-Merchant-3.0.0.dmg)** · [ZIP](https://github.com/megatih/parsec-merchant/releases/download/v3.0.0/Parsec-Merchant-3.0.0.zip) · [All releases and checksums](https://github.com/megatih/parsec-merchant/releases/latest) · [What changed](CHANGELOG.md)

![A ship at the Kaylon landing bay with shortcuts to trade, ship services and crew](docs/screenshots/flight-port.png)

## Install

1. Download the **DMG** and the matching **[DMG checksum](https://github.com/megatih/parsec-merchant/releases/download/v3.0.0/Parsec-Merchant-3.0.0.dmg.sha256)**. If you prefer the ZIP, use the **[ZIP checksum](https://github.com/megatih/parsec-merchant/releases/download/v3.0.0/Parsec-Merchant-3.0.0.zip.sha256)**.
2. Verify the download in Terminal. From the folder containing both files, run `shasum -a 256 -c Parsec-Merchant-3.0.0.dmg.sha256`. Substitute `zip` for `dmg` if needed. Expect `OK`. Stop if verification fails.
3. Open the disk image, drag **Parsec Merchant** onto **Applications**, then eject the disk. For the ZIP, double-click to expand it and move the app into Applications.
4. Open **Parsec Merchant** from Applications. Choose **Quick Start** to play or **New Game** to choose a ruleset, skills and galaxy.

**First open** — The app is ad-hoc signed and sandboxed. It has no Apple Developer ID signature or Apple notarization. macOS may block it. If you trust this download and verified it, attempt to open it once, then go to **System Settings → Privacy & Security → Open Anyway** and confirm. Follow [Apple’s guidance](https://support.apple.com/en-us/102445). Leave system security settings enabled. Stop if macOS reports damage or malware.

**Upgrading from 2.x** — Export a copy of any career you want to back up, quit the old game and replace the app in Applications. Release builds keep the same save location and file format. Open your existing slot from the welcome screen. A Debug build uses its own separate storage.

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

[More screenshots](docs/screenshots) · [How the ships and environments are made](docs/design/FlightArt.md)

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
git clone https://github.com/megatih/parsec-merchant.git
cd parsec-merchant
xcodebuild -project SpaceTraderMac.xcodeproj -scheme SpaceTraderMac \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/DD clean build
open "build/DD/Build/Products/Debug/Parsec Merchant.app"
```

In Xcode, open `SpaceTraderMac.xcodeproj`, select the **SpaceTraderMac** scheme and **My Mac**, then press **⌘R**. For a local distribution, install [uv](https://docs.astral.sh/uv/) and run `scripts/release.sh`. The checked DMG, ZIP and SHA-256 files appear in `dist/`.

The rules engine, persistence, audio and simulation tools live in [ParsecKit](Packages/ParsecKit). The [Mac app](SpaceTraderMac) uses SwiftUI, AppKit and Metal. See the [contributor guide](CONTRIBUTING.md) for tests and packaging, the [specifications](docs/specs) for gameplay rules and the [QA report](docs/QA-REPORT.md) for release checks and remaining manual coverage.

## Credits and license

Based on **Space Trader** by Pieter Spronck, with additional coding by Sam Anderson and Samuel Goldstein, and **Space Trader for Windows 2.01** by Jay French and David Pierron. See [the full credits](CREDITS.md) and the About window.

The game combines original ImageGen artwork, Blender models, Metal rendering and procedural planets, icons and sound. It uses no original Space Trader images. This project is unaffiliated with HermitWorks Entertainment.

Free software under the [GNU General Public License, version 2 or later](LICENSE).
