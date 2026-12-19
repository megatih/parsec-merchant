# Parsec Merchant production artwork

The app bundles the [art directory](../../SpaceTraderMac/Resources/FlightArt). A player needs no network connection, Blender installation or image service.

The [window layout review](WindowFit.md) covers the four ending scenes and purchase sheet. The purchase preview uses the same sheet rendering path as the enlarged inspection view. In the end-of-game summary the scene keeps its 16∶9 aspect ratio while the separate career card retains its PNG export size.

## Source material

The two design studies are [docked cockpit](docked-cockpit-concept.png) and [pirate cameras](pirate-camera-study.png). Their [cockpit prompt](docked-cockpit-prompt.md) and [camera prompt](pirate-camera-prompt.md) accompany them. They are concept illustrations. Gameplay is rendered independently.

[FlightArtPrompts.json](FlightArtPrompts.json) contains the prompts for the fourteen original PNGs produced with OpenAI ImageGen. The stored files are the production sources. Regeneration is stochastic. The [SHA-256 register](FlightArt.sha256) records the exact production files, models and both studies. Run `scripts/license-check.sh` to compare them and check the original game resource exclusion. The art pipeline uses no Space Trader pictures.

| Asset | Role |
| --- | --- |
| Harbor, Berth, Docks | Welcome, local landing bay and four additional port environments |
| Rooms | Workshop, crew lounge, bank and private quarters |
| DeepSky, Canopy | Background and the pilot's foreground frame |
| Moonbase | Lunar settlement over the existing projected world |
| Stories | Artifact, reactor, sculpture, antidote, medicine, moon deed, tonic, fleet and rift |
| RosterA–D | Commander, named characters and seeded crew portraits |
| Cargo, Fittings | Ten goods and sixteen weapons, shields and gadgets in game table order |

The images are cut into cells in memory. The last row of RosterA contains three wider captain portraits. Crew identities follow the galaxy and crew ID, with a separate name-dependent pool for the commander. There are 63 portrait sources, so different careers can share faces. The source pictures are fictional characters.

## Fleet

The [fleet brief](Photorealistic-Fleet.md) describes the size comparisons, controls, ship classes and equipment. Run `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python-exit-code 1 --python scripts/flight-models.py` from the repository root with Blender 5.3.1. It writes an editable library of hulls and components to `build/flight-check/Fleet.blend`. The app assembles the pieces at runtime. Review the renders and refresh only the changed model entries in the SHA-256 register after an intentional rebuild.

The generator makes 17 base meshes, 15 equipment models and 18 structural parts. Each hull has attachment positions in local coordinates. The X axis points forward and Z points up. The [assembler](../../SpaceTraderMac/Art/FleetAssembly.swift) selects compatible components and places installed equipment in slot order. Hidden bays remain concealed. A standard ship's livery seed selects its manufacturing options. The custom ship's specification determines its structure, independently of its current condition and loadout.

### Binary format

The little-endian PMF2 header occupies 40 bytes. It contains the four magic bytes, three UInt32 counts for vertices, indices and coarse indices, then the minimum and maximum XYZ coordinates as six floats. Each vertex occupies 24 bytes and stores three floats for position, a UInt32 containing three 10-bit normal coordinates, four bytes for material, ambient visibility, sun visibility and padding, then two half floats for the coordinates on the developed surface. UInt32 triangle indices follow, with fine details last. A JSON object at the end holds the attachment positions and subdivided hull bounds used for camera framing.

### Lighting and camera

The [Metal renderer](../../SpaceTraderMac/Art/FlightMetal.swift) computes a depth map for the fully assembled model and reuses it as the camera moves. The [shader](../../SpaceTraderMac/Art/FleetShader.swift) combines those shadows with baked ambient visibility, lighting from the star, reflections sampled from the berth, material roughness, wear and running lights. Thumbnails omit small details. An unavailable Metal pipeline falls back to the software portrait. Gameplay needs no Blender installation. Planet assets and rendering stay unchanged.

## Checking a build

- Run `scripts/verify.sh` for the package, gameplay, app, code quality, icon, license and protected-file gates.
- FleetRenderTests draws all 17 base models through the actual Metal pipeline. Look for the Fleet, Detail and Variants attachments in the test result. Its GPU timings measure the cached drawing pass only.
- The FlightTests suite checks the bundled resources and shader. FlightUITests exercises the port, cargo, inspection, services, chart, retirement and pirate cameras. Its XCTest attachments show the actual window.
- Compare the screenshots with Reduce Motion and Increase Contrast enabled. Check the ten rows, the planet, target and warp actions at minimum size. The controls remain available without dragging.
- Run `scripts/bench-map.sh` for the Release chart benchmark. A passing chart benchmark does not measure animation frame pacing.
