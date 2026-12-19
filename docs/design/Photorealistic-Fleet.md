# Photorealistic ships and equipment

Players should be able to tell what a ship does from its shape and size. Close inspection should reveal how the ship was built, how its equipment fits and how it could work in the world of Parsec Merchant.

## In scope

- Give each ship a distinct silhouette and proportions informed by its name and capabilities. Keep the science fiction designs mechanically plausible.
- Give ships within each class extensive structural and cosmetic variation. Two ships with identical equipment can differ in cockpit framing, engine housings, radiator layout, plating, paint and wear. Both must remain recognizable as the same class with the same capabilities.
- Generate each custom hull entirely from its specifications. Replace the manual silhouette choice with a live view of the design. The same specifications should produce the same hull in the preview, after purchase and after reloading.
- Preserve realistic relative sizes in encounters and comparisons. Use a common physical scale for seats, hatches and service panels. In individual inspections, adapt the camera to the ship. Fit mode should keep the whole hull, wings, tail and installed equipment visible throughout a rotation.
- Replace the blocky hulls and fittings with more detailed forms, realistic materials and lighting that hold up as the player rotates the ship.
- Vary the shape and construction of attached equipment so players can recognize different hardware.
- Correct horizontal mouse dragging. A detail on the near side of the ship should follow the pointer left or right.
- Preserve the existing planets and game rules.

## Findings before the redesign

The [model generator](../../scripts/flight-models.py) builds most ships from a shared body and cockpit. The [Metal renderer](../../SpaceTraderMac/Art/FlightMetal.swift) receives equipment IDs, but mainly uses them to show or resize the same slot geometry.

The [ship tables](../../Packages/ParsecKit/Sources/ParsecEngine/Rulesets/Windows201Tables.swift) assign the Flea one crew member and 10 bays, and the Termite three crew members and 60 bays. Their base models measure roughly 6.05 and 5.90 model units in length, respectively. The renderer ignores the size class when framing them.

The port, shipyard, equipment screen and designer all use [the same inspection view](../../SpaceTraderMac/Art/FlightArt.swift). Both the drag preview and the stored angle apply the horizontal motion in reverse. Check both directions during the drag and after release, including when zoomed in. Preserve vertical rotation, zoom and reset.

The [designer](../../SpaceTraderMac/Views/Designer/DesignerView.swift) shows the chosen silhouette in the preview. Both Save Template and Construct pass on a [design](../../Packages/ParsecKit/Sources/ParsecEngine/Systems/Ships/Designer.swift) that contains the name, size and capacities but omits the silhouette. A custom design can have up to five slots per equipment category. The current models only provide three weapon, three shield and four gadget positions.

## How a custom ship takes shape

The [shipyard quote](../../Packages/ParsecKit/Sources/ParsecEngine/Systems/Ships/Designer.swift) already contains the specifications that [construction](../../Packages/ParsecKit/Sources/ParsecEngine/Systems/Services/Services.swift) stores on the ship. Use those values for the preview and the finished hull. Existing saves and templates contain the required inputs. No new field is needed.

| Design input | Physical effect |
| --- | --- |
| Size and cargo capacity | Establish the volume and balance of the hull, including cargo frames, loading doors and access routes. |
| Crew quarters and fuel capacity | Allocate pressurized space and place tanks near the propulsion system. |
| Hull strength | Change structural depth and armor coverage. |
| Weapon, shield and gadget capacity | Reserve mounting points with clearance for each piece of equipment. |

For example, raising a design's cargo capacity can lengthen the hold. Loading freight later leaves that structure intact. Damage affects the finish, refueling leaves tank dimensions alone and a weapon swap changes the hardware at its mount. Test construction with transferred gear as well as empty slots.

## Fleet design

- Keep a few identifying features common to each class. A Mosquito could have a long sensor nose and two forward weapon positions. One build could carry its radiators along the spine and another could split them between two engine nacelles.
- Keep each ship's construction consistent across views and reloads. Changing equipment should affect the fitting and its connections without rebuilding unrelated parts of the ship.
- Build separate models for the six weapons, three shields and six visible gadgets. Match each to its catalog appearance and function. Leave hidden cargo bays concealed. Test repeated items and the fifth slot in each category.
- Give close views smooth curved surfaces, beveled plate edges, recessed joints, heat staining and distinct responses to light for glass, coated metal, bare alloy and ceramics. Place wear around working parts. Avoid a uniform grid of seams across unrelated materials.
- Share indexed mesh buffers between ships. The [renderer](FlightArt.md) uses smooth normals, shadow maps that include installed hardware and fewer fine details in thumbnails. The test records the GPU cost of a rotating Termite and a pair of ships.

## In-game renders

- [Fleet overview](../screenshots/fleet-overview.png) shows the game models in engine order. Each ship uses its own inspection framing. The first ten, in reading order, are Flea, Gnat, Firefly, Mosquito, Bumblebee, Beetle, Hornet, Grasshopper, Termite and Wasp.
- [Variants](../screenshots/fleet-variants.png) compares three Gnat builds, three Hornet builds and three custom layouts at the same viewing angle. The custom examples illustrate geometry and do not represent price quotes or limits at a particular yard.
- [Detail views](../screenshots/fleet-detail.png) show the Gnat, Wasp and a custom build from the bow, stern and underside. [Expanded inspection](../screenshots/fleet-inspection.png) shows the viewer in the running game.

## Checks for review

- Compare a Flea and a Termite at a common scale, then rotate both in individual Fit views. Use a crew hatch to judge scale and check that the camera leaves room for the longest fittings.
- Inspect variants of one class from the front, side, stern and underside. Check that the class is recognizable without its paint and that supports, exhaust paths and weapon clearances make sense.
- Save and reopen a custom template, build it, change one weapon, repair damage and reload. Compare the same hull features at each step.
- The [UI tests](../../SpaceTraderMacUITests/FlightUITests.swift) drag in both directions on all four inspection screens, including a return drag while zoomed in. When checking by hand, watch a detail on the near side for a jump when the pointer is released.
