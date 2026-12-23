# Panoramic glass and painted vehicle surfaces

> Describes the car used until 23 December 2026. The one that replaced it is in [godot-car.md](godot-car.md). The scripts named below are in Git history.

In the previous export, side windows and roof received a single 0.5 opacity
and the body lost its clear coat. The new adapter retains the coat and pane
roles independently of slot order. Existing Juniper caches use the material
signature and moving door material to distinguish the roof from the batched
rear sides. The cabin glass remains separate. Other car shapes require their
own glass boundaries. The fitted borders in solar.gdshader follow the local
metre frame in src/greenhouse.js. These are not measured transmission values.

The two materials share filtered flakes, water bead detail and a world-space
reflection lookup adapted from src/reflections.js. The clear coat uses native
lighting. As in src/glazing.js the [CC0 Illovo Beach Balcony](https://polyhaven.com/a/illovo_beach_balcony)
panorama already used for windows supplies a subdued horizon in daylight.
It is a proxy photographed elsewhere, independent of local car position.
See the [asset register](../godot/regions/malibu.json). No new maps, models
or viewport passes. The probe trial (v3) picked up the immediate street but
increased frame cost and reported seven texture RIDs at exit. It was removed.
Local moving reflections, side-window distortion and water flow are open.

A scratch vehicle-only Chromium extraction produced the same 12,253,244-byte
GLB byte for byte. The updated metadata changes only optical roles. Both
the legacy and new fixtures found one moving pane, two side groups, one
panoramic shell and four painted groups. Run node godot/check.mjs with a
generated project. For matched images run godot/tests/coachwork_views.gd
against that project, passing -- --capture-trial and an empty folder.

[Metal trials](../records/runs/engines/coachwork/metal.log) use 30 presented
intervals after 15 warm frames per pose. Compare before and matched on the
same M2. Counts are steady frame draws. Median increases ranged from 0.10
to 1.30 ms. The intermediate v4 had a 2.12 s stall. The final short 55 fps
capped drive had one 105 ms interval. No sustained performance claim.

## Integrated checks

Runtime aa1226e passed 43 native checks on the original cached data. The
vehicle-only extraction used the existing Vite / Chromium exporter stopped
after exportGroup('vehicle'). Merging only its material metadata produced
the packaged project. The original mesh bytes and remaining material fields
were identical. The signed macOS zip launched and captured 15 views. The
seven-view replay also ran against the new role metadata. The exterior
wiper, door and charging replay passed at both sites.

Run python3 godot/tests/coachwork_pixels.py with the raw comparison directory.
The old roof fails the dry contrast test (luma spread 74). The new dry
roof measures 23 and the wet roof 3, while the front window opening changes
the driver patch by 26 RGB levels. These are regression checks against an
exposed cabin, not measurements of physical transmission. The two caches
agree on these patches to rounding. Full images vary with animation.

The same seven views and roof and aperture checks passed with --economy appended after the output directory.

The two-driver boarding reel completed 528 frames (17.6 seconds at 30 fps) using the tagged project. This records existing animation and moving glass without changing boarding or handling.

## Independent review and regression

Fable found no blocking defects in aa1226e. The headless test now reloads
a tagged car with the metadata removed and compares the role of each mesh
by node path. All eight matched. A separate run passed on the original
untagged export. [Door in motion](../records/runs/engines/coachwork/door-open.jpg)
is frame 42 of the two-driver replay.

The repeated streaks on the roof in the rain chase view also appear in
the preceding Arc-738d32c package, before the bead shader. Compare the
202 × 98 region at (544,383) of the 1280 × 720 rain frame. Their source
remains open. The 0.69 paint multiplier is an artistic reduction to
preserve highlight detail on white panels. It also makes shaded paint
greyer and the additive flake contrast relatively stronger. Revisit
the daylight glint, grazing tint, bead highlights, roof shadow and cabin
transmission together. Dusk frames still exceeded 18.18 ms in normal mode.
