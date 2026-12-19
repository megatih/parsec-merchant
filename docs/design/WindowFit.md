# Window fit in Parsec Merchant 3.0.1

Every screen should fit its window as cleanly as the Bridge. At standard text size, players should see the entire ending and every action without scrolling, even at the minimum window size.

[View the current screenshots](../../README.md#screenshots) or [read the release notes](../releases/v3.0.1.md).

## Scope

- Check Welcome, all ten game sections and their tabs, transit, encounters, endings, sheets, overlays, and separate windows. Include the new game wizard, ship inspections, and the Designer.
- Check both moon victories, killed, and retired separately. Show the artwork, result, cause when present, score, high score outcome, full career summary, badges, and all five actions together.
- At larger accessibility text sizes, allow scrolling on the ending screen only when needed. Keep the result, score, and actions visible while the career details scroll.

## What changed

The [game window](../../SpaceTraderMac/App/ParsecMerchantApp.swift) starts at 1440 × 860 points and supports 1200 × 680 at standard text size. The [dock and status bars](../../SpaceTraderMac/Views/Shell/GameShellView.swift) leave 1200 × 600 points at that minimum.

The original ending put a scene, the result, up to 16 career rows and the actions in a single narrow column. Even at 1200 × 900, players had to scroll to reach the buttons. [GameOverView](../../SpaceTraderMac/Views/GameOver/GameOverView.swift) now uses two columns above one fixed row of actions. The scene keeps its 16∶9 proportions. The [career card](../../SpaceTraderMac/Views/GameOver/CareerCardView.swift) uses the available column width in the app and retains the 440-point layout for sharing.

```text
┌────────────────────────────────────────────────────────────────────┐
│ Dock and status bars                                               │
├───────────────────────────────┬────────────────────────────────────┤
│                               │ Commander and ship                 │
│          16:9 scene           │                                    │
│                               │ Career details and statistics      │
│ Result and cause              │                                    │
│ Score and high score outcome  │ Badges                             │
├───────────────────────────────┴────────────────────────────────────┤
│ Main Menu    High Scores    Share    Show Logbook     New Game…    │
└────────────────────────────────────────────────────────────────────┘
```

## Screen audit

The [two screenshot walks](../../SpaceTraderMacUITests/WindowAuditUITests.swift) cover 54 screens and states each. They use the standard text size with the main window at 1200 × 680 and 1440 × 860. Separate windows open at their own sizes. Each walk checks text and control bounds outside scrolling regions. The chart exposes offscreen systems for keyboard navigation, so the bounds check excludes those system markers.

| Screens checked | Result |
| --- | --- |
| Welcome, Bridge, Shipyard, Personnel, Bank, Quests, Options | Passed at both sizes. |
| Equipment, including a well-stocked port | Compact rows keep the offers and ship inspection controls in view. Longer inventories can scroll. |
| Commander Status | Rebalanced the panels and moved Show Statistics to the header. |
| Logbook, Statistics, Achievements | Put the three statistics charts side by side. The log and achievements still scroll as they grow. |
| Galactic Chart, legend with plotted route, selected system, separate chart window | The legend previously pushed Clear and Warp off the chart. The controls now share the available space, and long itineraries scroll within their panel. |
| High Scores, About, license, Help | The license sheet now fits within About. The other windows passed. |
| Settings General, Sound, Intelligence and Advanced | Increased the tab height to expose the bottom controls in Sound and Advanced. |
| Open, delete confirmation, Find System, ship purchase, retirement, all six New Game steps | The purchase sheet now draws its ship preview and keeps the price and actions visible with a long transfer list. The preview, Buy Ship and Cancel were checked at minimum, default and large-text sizes. The other flows passed. |
| Combat before and after attacking, arrival report, newspaper, feed, transit, trade in orbit, arrest report, mission card and offer, plunder | The shared sheet layout limits the height of long lists while leaving actions accessible. |
| Port, hold, hull, expanded inspection, shipyard inspection, Designer | Passed at both sizes. |
| End of game | Both moon victories, death and retirement fit at the minimum size, including all five buttons. |

## Regression checks

- Both 54-screen walks passed. The [large-text walkthrough](../../SpaceTraderMacUITests/LargestTextSizeUITests.swift) also passed all 47 catalog screens and states at the largest supported text size on the test display.
- In the running app, the retirement summary was resized from default to minimum. All four endings exposed the five actions without scrolling. Show Logbook and Back to Summary worked, Return opened New Game and the retirement flow opened High Scores.
- [Ending layout tests](../../SpaceTraderMacTests/GameOverLayoutTests.swift) use the seven [Bridge sizes](../../SpaceTraderMacTests/BridgeLayoutTests.swift) from 1200 × 680 to 2560 × 1380 and the four larger text-size minima. They check bounds, overlap, artwork proportions, action target sizes and absence of scrolling. Fixtures cover long names, badges, both death causes and reopened saves with optional fields missing. [Sharing tests](../../SpaceTraderMacTests/GameOverHighScoreTests.swift) check deterministic PNG output.
- [Additional layout tests](../../SpaceTraderMacTests/WindowFitTests.swift) render an 18-hop route, including the separate chart at 640 × 480 and 1000 × 720, and check Commander Status and Statistics. They also measure 13 sheets, covering the cheat console, developer tester, price details, fuel, repairs, dumping, jettisoning, a full plunder list, ship transfers, escape pod and reactor reports, a mission result and making room for cargo.
- [Window UI tests](../../SpaceTraderMacUITests/WindowFitUITests.swift) check ending actions and chart controls in the running app. To repeat both full walks, run `PM_EXPORT_SCREENSHOTS=1 scripts/export-screenshots.sh --manual` and look for `qa-manual-fit-min-*` and `qa-manual-fit-default-*`.

The checks use representative game states and English text. They do not exhaust every save, translation or combination of display settings. The additional sheets are measured in hosted views. System-owned dialogs such as the Share menu are outside the layout tests.
