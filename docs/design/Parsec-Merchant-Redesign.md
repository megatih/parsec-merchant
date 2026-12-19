# Parsec Merchant interface, art and animation redesign

> Design brief. See [production artwork](FlightArt.md) for the shipped 3.0 implementation and [screenshots](../../README.md#screenshots) for actual gameplay.

Redesign the whole game so the player feels like an independent trader trying to earn enough to retire on a moon of their own. Make the world and its motion look as real as possible while staying true to the story, from routine cargo runs to pirate encounters.

The [implementation roadmap](Parsec-Merchant-Roadmap.md) dates from 18 December 2026. It covers all nine milestones. The first playable trip tests both the visual quality and the pace of trading before production expands to the rest of the game.

## In scope

- Rethink how players navigate, read information and take action across every screen, from starting a career through its ending.
- Make an immersive cockpit the player's home base. Keep frequent trading actions within reach and let players visit interactive locations such as the shipyard.
- Take players directly to each location with a cinematic transition. Inside the 3D scene, let them rotate ships, inspect objects and interact with characters.
- Replace all graphics outside the planets, including ships, people, ports, cargo, equipment, space, charts, story scenes and interface artwork.
- Bundle original artwork, models and textures. Use Blender, AI-generated artwork, real-time rendering and cinematic effects to achieve the most realistic result possible. A larger installation is acceptable.
- Redesign all animation outside the planets, including travel, encounters, environmental motion and feedback when players act.
- Switch between cockpit and exterior views as the action unfolds. Let the player switch cameras manually during flight and combat.

## Out of scope

- Changes to the planets. Preserve their appearance, motion and rendering. The [planet protection check](../../scripts/protected-check.sh) covers 22 files, including shared map and space drawing code. Check planets in charts, story scenes and endings as well as on the bridge.

## Design decisions

| Choice | Why it fits | Tradeoff |
| --- | --- | --- |
| Cockpit with interactive locations | Players can trade from their seat and visit a hangar to examine a purchase. | Instruments need more space when the player compares prices. |
| Original bundled art and real-time 3D | Detailed surfaces and faces can coexist with moving machinery and changing equipment. | More storage, asset production and hardware testing. |
| Direct cinematic visits | Every service is a selection away. The player can inspect objects and talk to people on arrival. | Exploration focuses on each destination. Walking through connecting corridors is outside this design. |
| Automatic camera with manual switching | A player can see the impact on the ship or stay in the pilot's seat. | Camera changes need stable controls, skippable motion and a way to hold a chosen angle. |

## How the interface could work across the game

Use the [47 states in the current interface tests](../../SpaceTraderMacUITests/UISurfaceCatalog.swift) as a starting point. The following proposals also cover features outside that list, including the ship designer, special cargo decisions, app icon, career card and individual endings.

| Part of the game | What the player sees and does |
| --- | --- |
| Welcome, saves and new career | Show a berth with the player's ship when a safe preview is available. Resume a career or start a new one. Review commander, difficulty, rules, skills and galaxy before departure. Keep quick start, backups, import, export and clear deletion warnings. |
| Cockpit and market | Read cash, debt, cargo space, fuel, hull and shields at a glance. Compare prices, change quantities, see reserved funds and distinguish selling cargo from paying to dump it. |
| Local and galactic charts | Use a clear instrument display over the star field. Keep routes, search, filters, heatmaps, zoom, range and the separate chart window. Show only information the player has discovered. |
| Shipyard, designer and outfitter | Inspect a ship at scale in the hangar. Preview changes on the model, compare capacity and price, and see the cost of transfers and potential losses before confirming. |
| Personnel, bank and commander | Meet available crew in a hiring area. Compare skills, quarters and wages. Review loan terms, insurance and departure costs at the bank. Keep reputation, finances and ship condition together on the commander's record. |
| Encounters and arrival | Tie each action to the current contact, from a police inspection to a trader's offer. Preserve plunder, cargo limits, surrender, arrest, escape and arrival reports. Show any pending decision before routine news. |
| Quests, news and logbook | Show contacts, destinations and deadlines together. Match the [event artwork](../../SpaceTraderMac/Art/NarrativeVignette.swift) to the story, from Japori medicine to the stolen Scarab. Separate the local newspaper from personal reports, statistics and achievements. |
| Endings and scores | Use the player's final ship in [all four endings](../../Packages/ParsecKit/Sources/ParsecArt/Scenes/Endings.swift). Distinguish destruction, retirement and both moon endings. Carry that outcome into high scores and the exported career card. |
| Other controls and graphics | Redesign the app icon, badges, menus, tooltips, confirmations, options, settings, cheats, help, credits and error states. Preserve familiar macOS keyboard and window behavior. |

Keep instrument lettering, prices and actions crisp at every window size. Use physical materials for the frame, tactile switches and surrounding world. Use live, scalable text for all meaningful data and commands. Pair color with words or shapes so warnings survive glare and different display settings.

## Visiting a port

![A merchant ship's cockpit overlooking a working cargo berth. The crane, containers and freighter are visible through the canopy above the instruments.](docked-cockpit-concept.png)

This [ImageGen concept](docked-cockpit-prompt.md) illustrates the view on arrival. The instruments use sample data. Their layout, the materials and the lighting are proposals.

### Proposed flow

1. **Dock.** The player sees a crane positioning cargo beside the ship. The flight controls show that the ship is docked.
2. **Trade.** The instruments expand, leaving the dock visible above them. At the [current minimum window size](../../SpaceTraderMac/Views/Bridge/BridgeLayout.swift) of 1200 × 680, aim to show all ten goods alongside the destination chart. Changing the target updates the [comparison](../../SpaceTraderMac/Resources/Help/market.md), including which prices are estimates and how old past quotes are.
3. **Visit the shipyard.** Inspect a ship in its berth and compare it with the current ship. Visit the outfitter to change fittings. Return to the cockpit with the chosen destination still set, then check whether the new ship can reach it.

Keep the [existing six-click trading sequence](../../SpaceTraderMacUITests/BridgeUITests.swift) available from the cockpit. Players can sell all cargo, buy a full load, refuel, compare two destinations and depart. Preserve the keyboard route and make camera movements skippable.

Give every service a visible control and keyboard shortcut alongside the objects in the scene. Selecting Shipyard brings the player straight to the hangar. At a port without ship sales, explain what services are available before the player makes the trip. Keep fuel and repairs accessible at low technology levels.

## Flight and encounters

![Two views of a pirate hitting the merchant ship's shield. The cockpit view puts the attacker close to the pilot. The exterior view shows both vessels and the point of impact.](pirate-camera-study.png)

This [camera study](pirate-camera-prompt.md) shows two angles on the same event. It omits the live controls. The camera alternates automatically between the cockpit and the exterior, and players can choose the camera themselves.

**Proposed controls.** Offer Auto, Cockpit and Exterior in a fixed location and through the keyboard. Keep a manual selection until the player returns to Auto. In Auto, use the cockpit for decisions and brief exterior shots for maneuvers and impacts. Suppress automatic cuts and camera shake with Reduce Motion.

1. **Depart.** The ship leaves its berth under maneuvering thrust and coasts as the thrusters dim. Use the ship's actual fittings and markings from [ArtAdapters](../../SpaceTraderMac/Art/ArtAdapters.swift) throughout the flight.
2. **Meet a pirate.** Stop the travel sequence at contact. Identify the other ship, show both vessels' hull and shield status, and offer only the [actions available for this encounter](../../SpaceTraderMac/Views/Encounter/EncounterView.swift). Keep commands, keyboard focus and the log stable across camera changes.
3. **Resolve the exchange.** If the shield absorbs a hit, show a local flare at the point of impact. Show hull damage only when the hull takes damage. Keep the final outcome visible in the log or report even if the encounter ends immediately.
4. **Continue.** Resume the remaining trip only if the outcome allows it. Skipping a shot must never skip a decision, apply a trade twice or change the outcome.

The game already resolves events before [playing travel](../../SpaceTraderMac/Session/TransitPlayback.swift) and [planning combat effects](../../SpaceTraderMac/Art/CombatEffectPlanner.swift). Drive the camera and effects from these records. Keep fast travel and the existing [Reduce Motion behavior](../../SpaceTraderMac/Accessibility/MotionPolicy.swift), using stable views, gauges and text for every result. An ordinary uninterrupted trip currently plays for 1.2 seconds. Avoid adding a compulsory film to every jump.

## Artwork and animation

**Use original assets alongside live graphics.** Model ships and environments in Blender. Combine detailed materials, generated portraits and textures with real-time lighting, animation and live interface controls. For example, the crane should follow a load while the instruments show the actual transaction. Test a working scene on the target Mac before setting a performance target.

**Let the local economy shape each port.** A proposed treatment pairs basic cargo handling at a remote trading post with automated berths at an advanced shipyard. Use the game's [technology levels](../../Packages/ParsecKit/Sources/ParsecEngine/Model/Enums.swift), [ship availability](../../SpaceTraderMac/Resources/Help/shipyard.md) and [equipment inventory](../../SpaceTraderMac/Resources/Help/outfitter.md) to decide what players see and can buy. The large hangar in the illustration is one example.

**Artwork provenance.** The [guidelines](../../CONTRIBUTING.md) and [asset check](../../scripts/license-check.sh) cover the registered original art, meshes and procedural drawings.

**Keep people and ships recognizable.** Use stable character identities for the commander, crew, named captains and story contacts across scenes and saves. Give each of the [ten standard ships, custom designs and special encounters](../../Packages/ParsecKit/Sources/ParsecArt/Ships/ShipArtInput.swift) a distinct silhouette. Match fittings, damage and paint to game data. Use wear, markings and behavior to distinguish a trader from a pirate or police vessel of the same class.

## Proposed technical design and checks

**Keep the game rules intact.** Keep the three rulesets, saved careers, scoring and quest outcomes compatible. Keep the [protected game logic](../../scripts/logic-frozen.sh) unchanged. New views send the same game commands. A [record of each step](../../SpaceTraderMac/Session/StepRecord.swift) drives the scene, camera and effects. Switching viewpoints changes presentation only.

**Separate live controls from the 3D scene.** Use SwiftUI for accessible controls and a separate Metal renderer for the world. Export reusable models, materials and animation from Blender. Keep the planet layer independent and preserve its inputs in the [chart](../../SpaceTraderMac/Map/GalaxyMapRenderer.swift), story scenes and endings. Pause hidden scenes and provide a still view while loading or if a scene cannot render.

**Check playability on the Mac.** Try one dock, a loaded ship and a pirate encounter together. Measure frame times, memory, installation size, responsiveness and the [existing 5% idle CPU budget](../../scripts/idle-cpu.sh). Compare the result with the concepts on actual hardware. The illustrations establish a visual goal. Runtime fidelity and performance remain untested.

**Check the whole game.** Compare screenshots and motion at minimum and larger window sizes. Exercise pointer, keyboard, VoiceOver, larger text, increased contrast, reduced transparency and reduced motion. Verify save and reload, interrupted jumps, repeated combat actions, special events and all endings. Compare planets at fixed times and seeds alongside the [rendering tests](../../Packages/ParsecKit/Tests/ParsecArtTests/PlanetFrozenTests.swift) and [input tests](../../SpaceTraderMacTests/PlanetInputFrozenTests.swift).
