# Parsec Merchant implementation roadmap

> **3.0.1 status.** See [window layout verification](WindowFit.md), [production artwork](FlightArt.md) and [verification and remaining manual checks](../QA-REPORT.md). The milestones below document design targets. The release criteria and actual results are recorded separately.

The first playable result should let a player load cargo, choose a destination, launch, survive an ambush and dock again. It puts photorealism, the trading interface and the camera under real playing conditions before the team builds the rest of the fleet.

This proposal supports the [redesign brief](Parsec-Merchant-Redesign.md). Milestones continue from [M28](../../PROGRESS.md). The repository review used revision `2a4b6d6`. The targets below describe future work.

## Milestones and dependencies

| Milestone | Needs | Result that a player can try |
| --- | --- | --- |
| M29 · Cockpit and rendering | Current build | A working trading instrument in a lit cargo berth, with the existing planet intact |
| M30 · First playable trip | M29 | A complete short trading run and a repeatable pirate encounter with camera control |
| M31 · Career, market and charts | M30 | A player can start or resume a career, compare all goods and plan a multi-stop route |
| M32 · Fleet and ports | M30 | Direct visits to distinctive ports, a full shipyard, outfitter and ship designer |
| M33 · People and finance | M31, M32 | Hiring, banking and commander records with consistent character identities |
| M34 · Travel and encounters | M31, M32 | The complete contact, combat, travel and arrival sequence across all rulesets |
| M35 · Stories and records | M33, M34 | Quest scenes, news, reports, logbook and achievements that reflect the player's choices |
| M36 · Endings and app details | M31–M35 | All endings, career exports, app icon and remaining windows and interactions |
| M37 · Whole game verification | M29–M36 | A local release build with evidence for the complete redesign |

M31 and M32 can proceed independently once the playable trip works. The same applies to M33 and M34 once their inputs are ready. Keep existing routes usable until their replacements pass the corresponding checks. The early trip is a proof of the approach. Completion requires all nine milestones.

## M29 · Cockpit and rendering

Capture the current game in an isolated test profile. Record the [existing interface states](../../SpaceTraderMacUITests/UISurfaceCatalog.swift), key bindings, gameplay results and planets with fixed inputs. Make a coverage list that ties each screen, graphic and animation to its replacement, test and review image or recording. Include states that require debug scenarios.

Reconcile the current [artwork rules](../../CONTRIBUTING.md), [art requirements](../specs/ART.md), [portrait decision](../adr/0005-portrait-style.md) and [interface requirements](../PRD-UI-Revamp.md) with the approved direction. Update the matching audits as the new work lands. Keep the checks for protected sources, gameplay, accessibility and copied art. The [trace script](../../scripts/spec-trace.sh) treats every requirement as due from M28 onward. Introduce new requirement IDs with their evidence.

Build one cockpit, a moving loader, a freight container and the starter ship at a working berth. Use the [arrival illustration](docked-cockpit-concept.png) for light, depth and wear. Make the price display a real SwiftUI control. Give the camera a clear line of sight to the loader and leave text outside reflections and bloom.

**Pass when** the player can buy a unit of water and see the correct cash and hold change once, even when the scene is loading. Inspect the result at 1200 × 680 and 1728 × 1050. Compare the live planet, its still fallback and the fixed planet samples with the baseline. Record the first performance measurements before expanding production.

## M30 · First playable trip

Connect the cockpit, trade controls, nearby chart, berth inspection, departure and return. Use the [existing scenarios](../../SpaceTraderMac/App/ScenarioRunner.swift) and [test seeds](../../SpaceTraderMacUITests/UITestFixtures.swift) to show both a quiet run and an attack. Use the actual ship and installed equipment in each scenario. Add the three camera choices, skippable transitions and stable combat controls.

| Reproducible case | Evidence needed to pass |
| --- | --- |
| Modern, seed 11 | Buy, target, warp and sell. The arrival and balances match the current game. Run with normal and fast travel. |
| Modern, seed 13 | On the repeat trip, sell all, buy the maximum, refuel, compare two targets and depart in at most six clicks. Test the [keyboard path](../../SpaceTraderMacUITests/BridgeUITests.swift) separately. |
| Debug `pirateAmbush` | With auto-repeat off, seed 292 and target 46, six Attack commands defeat the pirate. Changing camera, skipping and using Reduce Motion leave the outcome, combat log and destination unchanged. |
| Interrupted play | Switch views during an impact, resize the window, lose focus, reload and return. No stale scene takes over. No choice or last-round result disappears. A camera switch alone never advances a round. |

Review a recording against the [two camera angles](pirate-camera-study.png). Check whether the pilot can identify the attacker, see what was hit and find the next action without waiting for an edit. If the scene is slow or the controls are cramped, adjust lighting cost, scene detail and framing here before making the other rooms.

## M31 · Career, market and charts

Redesign welcome, quick start, the six new-career decisions, save management and the main cockpit. The [save summary](../../Packages/ParsecKit/Sources/ParsecPersistence/SaveEnvelope.swift) lacks ship data. Show a representative berth until a read-only preview is available. Browsing a save must leave its Ironman status, generation and autosave untouched.

Build the full ten-good trade display with quantity, purchase cost, stock, local prices, destination estimate or dated observation, profit per unit and reserved cash or bays. Show travel expenses separately. Integrate price details, illegal goods, dumping, refueling, repairs, messages and quests. Make the trade view directly available on repeat arrivals.

Redraw both charts, routes, star fields, markers, range, wormholes, filters, heatmaps, tracking and the separate chart window. Preserve planet sprites at every zoom. Use only known information for distant systems.

**Pass when** all three rulesets can start, save, reload and complete a trade. Verify the six-click loop, largest text at its supported minimum, empty and full holds, missing prices, unreachable destinations, import and backup recovery. Compare route selection on the embedded and detached charts. Cover every previous shortcut and visible action.

## M32 · Fleet and ports

Model the ten standard hulls individually. Build the custom ship from compatible sections. Complete the other [ship art cases](../../Packages/ParsecKit/Sources/ParsecArt/Ships/ShipArtInput.swift), including the alien vessels, unusual craft, space monster and bottle. Match the mount count, paint, markings, damage, disabled state and cloaking to the current inputs. Hidden cargo bays must stay invisible from outside.

Produce the port directory, hangar, designer, workshop and cargo handling areas. Use direct visits with short transitions and a visible return control. Vary the environment using local technology, size, government, resources and current events. Keep the shipyard's offer list authoritative. Show the cost of trade-in, transfers and losses before purchase.

**Pass when** all 17 art cases render, distinct hulls read in silhouette, every legal fitting appears in its correct slot, and a saved ship matches after reload. Compare a port without stock against seed 24 with ships for sale. Exercise a specialist designer, Palm without the designer, a rejected sale and a changed fuel range on return. Check that the six weapons, three shields, seven gadgets and ten goods have distinct artwork.

## M33 · People and finance

Design a hiring area, crew displays and banking terminal. Connect character interactions to available game actions. Present skills, quarters, wages, debt, insurance, reputation and the next departure costs where the player makes each decision. Keep crew and quest contacts consistent in person, on the roster and on incoming calls.

**Pass when** the [identity tests](../../SpaceTraderMacTests/PortraitSeedTests.swift) cover every crew ID and the named captains across saves. Inspect faces at both roster and conversation sizes. Try full quarters, no candidates, hiring and firing, unavailable credit, borrowing, repayment and an insurance change. Compare every balance and restriction with the game preview.

## M34 · Travel and encounters

Complete normal and wormhole travel, diversions, arrival, interrupted travel and the Dock progress and attention indicators. Stage police, pirates, traders, alien and quest encounters according to their behavior. Cover nonviolent actions, inspection, surrender, disabled craft, boarding, plunder, trade in orbit, cargo choices, arrest, rescue, escape pods and destruction. Keep imminent warnings and pending decisions ahead of routine news.

**Pass when** all 35 encounter types have the correct title, counterpart, actions and response. Use fixtures to test routing and played scenarios to verify actual models and outcomes. Check shields, misses, hull hits, cloaking, disabling and simultaneous destruction. Exercise auto-repeat, stop, cancel, skip, back-to-back encounters and a saved pending decision. A final impact must never obscure a report.

## M35 · Stories and records

Use the [quest index](../specs/QST-INDEX.md) and [event mapping](../../SpaceTraderMac/Art/NarrativeVignette.swift) to produce a scene list for each ruleset. For example, the [antidote bound for Japori](../specs/QST-JAPORI.md) occupies ten bays. Show the sealed shipment on pickup, keep it out of market controls and free those bays on delivery. Show the reactor warning only when the game reports it. Reflect [Gemulon's fate](../specs/QST-GEMULON.md) in the port the player finds there.

Redesign choices, quest tracking, arrival reports, the newspaper, activity feed, captain's log, trade intelligence, statistics and the 36 achievement emblems. Keep important consequences readable without watching an animation.

**Pass when** the 46 special event types, Palm's 37 events and [188 alert mappings](../../SpaceTraderMacTests/PresentationCoverageTests.swift) have coverage. Check success, refusal, expiry and failure where applicable. A reload preserves the same people, story stage, entries and unlocked achievements. No scene reveals an undiscovered event.

## M36 · Endings and app details

Stage destruction, retirement, buying a moon and the alternate moon ending. Use the player's final ship and the correct companions. Keep the existing planet projection and inputs in every applicable shot. Give scores and the career card a legible still drawn from the ending.

Finish the icon and its small sizes, menus, help, credits, tooltips, key hints, tips, confirmations, error states, cheats, developer views, settings and options. Include light and dark appearances and motion for focus, selection, gauges, alerts, awards and transitions. Retire superseded art paths after checking app, export, test and command-line consumers.

**Pass when** all four endings work with each standard hull and a custom ship, including their Reduce Motion frames. Verify repeated career exports, high scores, credit visibility, keyboard help and [icon regeneration](../../scripts/make-icon.sh). Every item on the coverage list must have a replacement or an explicit planet exemption.

## M37 · Whole game verification

Run each milestone's checks as it lands. At the end, repeat them against a clean local build with all art installed. Play a full career in Modern, Windows 2.01 and Original Palm 1.2.2. Use isolated copies of older saves. Include an Ironman game, an interrupted journey, an unavailable service and a failed asset load. Record the machine, display scale, build, ruleset, seed and remaining issues alongside the results.

| Area | Evidence needed to pass |
| --- | --- |
| Gameplay and saves | [Game logic check](../../scripts/logic-frozen.sh) passes, including the three galaxy fingerprints and 2,000 simulated games per ruleset. Confirm that old saves open, journal entries persist and camera changes leave game results unchanged. |
| Planets | [All 22 protected files](../../scripts/protected-check.sh) remain identical. Run the existing [planet render](../../Packages/ParsecKit/Tests/ParsecArtTests/PlanetFrozenTests.swift), [input](../../SpaceTraderMacTests/PlanetInputFrozenTests.swift) and [live rendering](../../SpaceTraderMacTests/PlanetLiveTests.swift) tests. Compare matched planet regions and rotation over time in the cockpit, charts, stories and endings. Check occlusion, color, rings and shadows after compositing. |
| Interface | Walk all 47 current states and every added state. Test light and dark modes, large text, long translated strings, keyboard, pointer, VoiceOver, focus restoration, increased contrast, reduced transparency, color independence and Reduce Motion. Preserve 36-point action targets. Report any skipped test and the equivalent evidence. |
| Art and motion | Inspect full-size gameplay captures and recordings of the dock, character interactions, hangar, flight, contact, impacts, quest outcomes and endings. Compare the same ship under different lights. Reject clipping, sliding parts, warped faces, unreadable text, inconsistent identities and mismatched combat results. |
| Build and package | Run [verification](../../scripts/verify.sh) with `--quick` during iteration, full verification at each checkpoint and `--ui` for changed flows and the final build. Include localization, warnings, coverage, icon and asset checks. Verify the app signature and launch from a clean local bundle offline. Check the files actually in the bundle. |

The [release workflow](../../CONTRIBUTING.md#release-process) checks the current version independently of the earlier milestone tags. Keep measured results and remaining manual checks separate in the QA report.

## How the graphics reach the app

**Author and review.** Use Blender for real geometry, joints, lighting studies and animations. Keep editable scene files and source textures outside the app target. Start with consistent units, mount points, camera positions and named materials. Use the two planning illustrations as visual references. Inspect the modeled berth, the same freighter under sunlight and its worn surfaces at close range before extending the style to other locations.

**Create reusable assets.** Make original portraits, surface textures and scenic elements with ImageGen where useful. Keep identity references, generation prompts and approved source images. Use rigged models for moving people and machinery. Match contact points, weight shifts and joint limits. Use smaller meshes and textures for distant objects. Keep written labels, prices, portraits' names and translated text in the interface.

**Light and animate.** Give materials separate color, roughness, metal and surface detail maps. Combine baked indirect light in fixed interiors with real-time shadows, reflections and engine light. In vacuum, continue the ship's motion when thrust falls. Use short thruster corrections for rotation and docking. Attach beams to weapon mounts, place shield hits outside the hull and give debris the ship's motion. Match action timing to existing audio and haptic cues.

**Export and package.** Prove a small Blender export in M29 with a rigid part, an articulated arm, a textured hull and a moving joint. Validate scale, orientation, materials and animation at several frames. A proposed exporter writes versioned mesh, joint and animation data plus optimized textures and thumbnails. Store the exports in the app resources and the exporter with the source. A normal Xcode build should need neither Blender nor online generation.

**Track provenance.** Record an ID, origin, author or tool, rights, source path, export settings, output checksum and intended use for each asset. Extend the [license check](../../scripts/license-check.sh) to check the register, including model formats. Allow documented planning images separately from game resources. Reject undeclared files, missing exports and copied original game art. Test both valid and invalid examples. Keep system symbols for standard Mac controls and restrict named game assets to one checked loader in the [source audit](../../SpaceTraderMacTests/SourceAuditTests.swift).

## Runtime responsibilities

| Owner | Responsibility | Failure or interruption |
| --- | --- | --- |
| SwiftUI views and [shared controls](../../SpaceTraderMac/Design) | Localized text, tables, focus, keyboard access, readable status and equivalent controls for selectable objects | Controls still work if the renderer is unavailable. Every disabled action explains why. |
| Game session and [presentation router](../../SpaceTraderMac/Session/PresentationRouter.swift) | Accept a command once, show its outcome and route the next allowed decision | A cancel, skip or camera change can never confirm a trade or dismiss a decision. |
| Scene and camera controller | Copy only approved visual inputs and event timing from the [latest accepted step](../../SpaceTraderMac/Session/StepRecord.swift) before another replaces it. Use [travel playback](../../SpaceTraderMac/Session/GameSession+Transit.swift) and the [effect planner](../../SpaceTraderMac/Art/CombatEffectPlanner.swift) as timing sources. | Cancel old shots and loads when the room, encounter or career changes. Keep the last result in the log. On rapid commands discard obsolete motion and display the latest state. |
| Metal renderer and asset cache | Draw the ship, port, sky, characters and effects. Load upcoming scenes off the main thread, reuse geometry and bound the memory cache. | Pause hidden views. A failed load displays a matching still or a labeled fallback. Report missing release assets as failures. |
| Existing [planet view](../../SpaceTraderMac/Art/PlanetPortrait.swift) and projector | Draw the same inputs, rotation and overlays in a separate layer. Compose the new space background independently. | Preserve the planet's current still fallback. Keep scene color grading, bloom and camera shake away from planet pixels. |

Register a separate camera command in the [key table](../../SpaceTraderMac/Keys/KeyBindingTable.swift) and run the [conflict audit](../../SpaceTraderMac/Keys/KeyAudit.swift). Preserve A for Attack, Option-A for auto-repeat and the existing Return and Escape behavior in travel and dialogs. Test camera selection with held keys, text entry and a pending confirmation.

## Performance and recovery

Retain the current macOS 27 and Apple silicon target. Measure the same release scenes on the available Mac at the same window size and scale before and after each major change. Use a second, lower-spec Mac when available. Report the hardware actually covered.

- Keep the [docked CPU limit](../../scripts/idle-cpu.sh) at 5% and the [chart benchmark](../../scripts/bench-map.sh) below 8 ms median at zoom 1 and 4. Check the current planet fallback and thumbnail budgets separately.
- For active 3D, start with a proposed target of 60 frames per second. Over a repeatable 60-second run, record median and 95th-percentile frame times, the longest stall and input latency. Aim for a median at or below 16.7 ms and a 95th percentile at or below 33.3 ms. Confirm feasibility at M30 before making a hardware claim.
- Measure startup, first entry into a port, peak memory, repeated room switches and installed size. Set budgets from M30 measurements. If needed, reduce distant detail, shadow resolution and reflection frequency first. Keep the instruments at display resolution and preserve the planet renderer.
- If a new scene misses its visual or interaction checks, retain the last working route during development and fix the scene before retiring that route. At completion, the normal path must display the redesigned assets. A fallback alone cannot pass the visual review.
