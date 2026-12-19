# Photorealistic art and animation for Parsec Merchant

> Design brief. See [production artwork](FlightArt.md) for the shipped 3.0 implementation and [screenshots](../../README.md#screenshots) for actual gameplay.

Redesign the game’s graphics and motion to look as real as possible while staying true to its space trading setting. Keep the existing planets exactly as they are.

## In scope

- Redesign all artwork outside the planets, including ships, crew, cargo, equipment, space backgrounds, story scenes, maps and interface graphics.
- Redo the animations outside the planets, including travel, combat, environmental motion and interface feedback.
- Preserve the game’s themes across every screen and encounter.

## Out of scope

- Changes to planet appearance, rotation or rendering. The [planet protection check](../../scripts/protected-check.sh) also covers shared drawing code.

## Proposed visual direction

Keep the [existing visual language](../PRD-UI-Revamp.md) of working spacecraft, a dark console and brass accents. Use directional sunlight, deep shadows, reflective cockpit glass and wear concentrated around hatches, cargo rails and engine housings. The ten ship classes should remain recognizable in silhouette.

**A flight from the shipyard to a pirate encounter**

1. The shipyard shows the player's actual fittings and brass stripe. The same [ship data](../../Packages/ParsecKit/Sources/ParsecArt/Ships/ShipArtInput.swift) determines the hull, equipment and markings in transit and combat.
2. Thrusters brighten as the ship accelerates, then taper as it coasts. The ship keeps moving while the thrust changes. Travel remains skippable.
3. A pirate flying the same class has mismatched salvage plates and red slashes. The [encounter view](../../SpaceTraderMac/Art/EncounterStage.swift) places impacts on the shield or hull according to the combat result. The log and gauges convey the outcome even with [Reduce Motion](../../SpaceTraderMac/Accessibility/MotionPolicy.swift) enabled.

**Artwork and animation.** The working proposal combines original portraits, textures and scenic artwork with ships rendered in 3D and effects driven by game events. Keep character identities stable across saves. This approach adds download size and requires a change to the [artwork rules](../../CONTRIBUTING.md) and [asset check](../../scripts/license-check.sh). Record the source and rights for each new asset and retain the check against copied game art.

**Cockpit controls.** The concept comparison uses the same freighter and cargo in both treatments. The three sample rows illustrate the style only. The [full cargo panel](../../SpaceTraderMac/Views/Bridge/BridgeCargoPanel.swift) needs all ten rows, price comparisons and trade controls visible together at the minimum window size.

| Treatment | What the player sees | Tradeoff |
| --- | --- | --- |
| A. Digital console | Realistic cargo thumbnails beside flat controls and aligned prices | Leaves the most space for trading data. |
| B. Physical cockpit | Machined bezels, amber lamps and raised metal keys | Adds depth but uses more space around controls. |
| Mixed | A’s compact tables and charts with B’s materials on the surrounding frame and key controls | Gives the cockpit depth while keeping dense information easy to scan. |

## Open questions

- Which treatment should guide the interface across the game?
- The proposed use of original bundled artwork alongside code remains subject to approval.
