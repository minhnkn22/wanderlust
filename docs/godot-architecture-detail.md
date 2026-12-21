# Malibu One native architecture detail · 22 December 2026

Base `3a03f92`. Branch `t3/malibu-architecture-detail`. This pass gives the baked houses of the Malibu slice real window frames, glass that behaves like glass by day, a plaster finish that knows where each wall starts and ends, and lit fittings over entrance doors. The massing, interiors, doors, collisions, cameras, maps, saves and the browser game are unchanged. The [earlier native architecture note](native-architecture.md) covers the interior-mapped rooms this pass builds on.

## What the audit found

Forty road views and twenty-three pedestrian views of the native scene at `3a03f92` were captured with the existing [environment harness](../godot/tests/environment_views.gd) and read alongside the baked geometry. They stay outside Git. Four faults stood out, in this order of how much they cost the picture.

1. **Frames behind the glass.** Both house recipes ([villas](../src/villas.js) and [architecture](../src/architecture.js)) bake a pane as a thin box standing in front of a dark band: 57 mm proud on a villa front, 35 mm on its sides, 93.5 mm on a generic house front and 56 mm on its end wall. Nothing stands in front of the glass, so a window wall reads as tinted film stuck on a board, with no jamb, sill or shadow line at any distance.
2. **Rooms that glow at noon.** The interior-mapped rooms were mixed at full strength in daylight, and every pane of a façade shared one normal. At 14:00 a street of houses showed orange lamplit rooms behind glass that reflected one flat patch of sky.
3. **Blank plaster.** Walls were one scanned stucco in world triplanar with a ground stain. No panel joints, no runoff below a parapet, no difference between one white block and the next.
4. **Black doorways.** After dark a cedar door was a dark rectangle beside a lit room. Nothing marked the way in.

The pier shops already carry authored casings and glazing bars. They needed the glass fix and nothing else.

## What changed

One cohesive pass, "openings and finish", in four parts that share the same records.

| Part | What is drawn | Where it lives |
| --- | --- | --- |
| Frames | Jambs, a mullion over every joint, a head, a sloped sill with a nosing, a meeting stile and pull on sliding panes, a threshold under a door leaf. Members reach back to the band and stand 50 mm in front of the glass, so the glass is set in by geometry and takes real light. A dark band gives bare anodised metal, a light one paint in the band's colour. | [frames.gd](../godot/malibu/addons/anka_world/architecture/frames.gd), [frame.gdshader](../godot/malibu/addons/anka_world/architecture/frame.gdshader) |
| Glass | Each pane has its own slight tilt, bow and roller wave. Rays reflected upward take the engine's own sky, rays reflected below the horizon keep the existing panorama, and by day the room behind is dimmed and cooled against the reflection. At night the rooms are as they were. | [pane.gdshaderinc](../godot/malibu/addons/anka_world/architecture/pane.gdshaderinc), [facade.gdshader](../godot/malibu/facade.gdshader) |
| Plaster | Control joints at panel spacing and at each storey, runoff streaks below a top edge, splash and dust at a foot, slow mottling and rain wetting. All are functions of where a pixel sits on its own block, carried per vertex, so nothing is a decal or an overlay. Dark trim keeps its paint. | [wall.gdshaderinc](../godot/malibu/addons/anka_world/architecture/wall.gdshaderinc), [plaster.gdshader](../godot/malibu/plaster.gdshader) |
| Entrances | A slim linear fitting on the band over each door and one shadowless light in front of it. Fittings come on one by one through dusk. About one house in seven is away and stays dark. | [entry_lights.gd](../godot/malibu/addons/anka_world/architecture/entry_lights.gd), [fitting.gdshader](../godot/malibu/addons/anka_world/architecture/fitting.gdshader) |

In the generated Malibu project this frames 9,164 of 9,179 panes in 1,376 runs on 383 buildings, lays wall coordinates on 717,930 wall vertices and puts fittings over 176 doors, 149 of them in use. The 15 unframed panes are pier windows that already have their own casing.

## How it is built

The split follows the repository rules: geographic input, regional rules, reusable recipes, generated placement and rendering are separate, and the shared part knows no place.

1. **Records** ([architecture.mjs](../godot/architecture.mjs), `node godot/architecture.mjs <generated-project> [style.json]`). The baked sections hold every building as runs of 36 vertices from `Batch.box`. The step reads them back as boxes and surveys them with geometric rules only: a pane belongs to the band that stands behind its whole width; what else stands thin against that band is a panel; a panel at lot level, as tall as the glass beside it and proud of the glazing line, is a door. No colour, index, name or coordinate is special. It writes `data/architecture.json` (runs, doors, the regional style, a report) and one gzip file of wall coordinates per section in `data/architecture/`.
2. **Regional style** ([malibu_architecture.json](../godot/regions/malibu_architecture.json)). Every size: sight lines, projection, sill, storey height, joint spacing, light colour, dusk window. Another region is another file.
3. **Engine module** ([addons/anka_world/architecture](../godot/malibu/addons/anka_world/architecture/README.md)). Builds frames and fittings from records and a style, and offers the wall and pane functions to any shader. It reads no game script, data file or place name and depends only on the environment module. Its README gives the record format.
4. **Game adapter** ([buildings.gd](../godot/malibu/buildings.gd)). Loads the records, lays wall coordinates on a section's wall surface before it is packed, swaps the wall material for the plaster finish, hangs frames and fittings on each section root so they stream with it, and follows the game's night level and rain.

[scenery.gd](../godot/malibu/scenery.gd) calls the adapter at four points and is otherwise unchanged. Without records, with `--no-architecture`, or in a fixture that lacks `buildings.gd`, scenery draws exactly as before. `main.gd`, `pacific.gd`, `pacific_sound.gd`, `home.gd` and every interior script are untouched.

A place that already knows its openings can write the same records directly and skip the survey. The survey exists because Malibu's buildings are only available as baked boxes.

### Counts for package checks

`scenery.buildings.counts()` returns a dictionary with these keys.

| Key | Meaning |
| --- | --- |
| `sections` | Loaded sections that have frames |
| `runs`, `panes` | Glazed runs and framed panes in them |
| `members`, `triangles` | Frame solids built and their triangles |
| `fittings`, `lights` | Entrance fittings, and those with a light (in use) |
| `lit` | Lights burning now in sections that are shown |
| `night` | Last night level given, 0 by day to 1; −1 before the first frame |
| `wall_vertices` | Wall vertices given coordinates |
| `plaster` | Whether the wall finish is in use (false in headless runs) |
| `build_ms` | Time spent building frames and fittings so far |

`scenery.buildings` is null when the pass is off or has no records.

## Evidence

Everything is in [records/runs/engines/architecture-detail](../records/runs/engines/architecture-detail/README.md). Pictures are 1280 × 720 frames of the static scene from [architecture_views.gd](../godot/tests/architecture_views.gd), reduced into paired sheets. "Before" is an untouched copy of the generated project at `3a03f92`. "After" is a second copy with this branch's scripts and records. Camera, hour, wave phase and weather match within each pair.

| Context | Day and night | What it shows |
| --- | --- | --- |
| Villa recipe, Carbon Beach, on foot | [villa.webp](../records/runs/engines/architecture-detail/villa.webp) | Window wall with frames and sliders; a cedar entrance by day and lit at 21:00 |
| Generic house recipe, 680 m west, on foot | [house.webp](../records/runs/engines/architecture-detail/house.webp) | A different builder, pane size, reveal depth and painted trim; a beachfront house with the sea behind |
| Terraced blocks, both sides of the road | [terraces.webp](../records/runs/engines/architecture-detail/terraces.webp) | Long window walls, plaster joints and runoff on balcony fronts |
| From the road, and the pier shops | [road-pier.webp](../records/runs/engines/architecture-detail/road-pier.webp) | The driver's view; glass only at the pier, where casings already existed |
| Arm's length | [close.webp](../records/runs/engines/architecture-detail/close.webp) | Jamb depth, stile, pull, sill and threshold on both recipes |
| Rain | [rain.webp](../records/runs/engines/architecture-detail/rain.webp) | Overcast glass and wet plaster |
| Driving, 250 m in 10 m steps | [14:00](../records/runs/engines/architecture-detail/drive-14.webp) · [21:00](../records/runs/engines/architecture-detail/drive-21.webp) | Five of 26 frames each |
| Walking, 25 m in 1 m steps | [14:00](../records/runs/engines/architecture-detail/walk-14.webp) · [21:00](../records/runs/engines/architecture-detail/walk-21.webp) | Five of 26 frames each |

**The fallback is the old picture.** The patched build run with `--no-architecture` was compared with the untouched base over all 126 frames: 64 are identical and the largest difference in any channel of any frame is 2 of 255 ([difference.txt](../records/runs/engines/architecture-detail/difference.txt)). The same file lists how much each fixed view changes with the pass on.

**The real game.** The full game (`main.tscn`, players, traffic, people, ocean) ran its own fifteen capture views with the pass on, with it off and on the untouched base, with no errors or warnings in any of the three. The café interior view is identical to the last bit. The café storefront view differs from the base by a mean of 0.001 of 255 with the pass on, the same order as two runs of the base, which differ by animation alone.

**Tests** ([tests.log](../records/runs/engines/architecture-detail/tests.log)).

| Test | Needs | What it proves |
| --- | --- | --- |
| [architecture.mjs](../godot/tests/architecture.mjs) | Node only | Two invented buildings of different recipes are emitted as the browser emits boxes, read back and surveyed against hand-worked records. One is then moved 1.8 km, turned 2.1 rad and emitted in reverse order with a stray quad in the soup: the records are the same building somewhere else. Upper-floor leaves are not doors, unbacked and double-backed glass is left alone, a pane with its own glazing bar is skipped, wall coordinates sit on their faces. It also guards the emission order in `src/geometry.js`, and with a project path checks the real records against the real sections. |
| [anka_architecture.gd](../godot/tests/anka_architecture.gd) | Any project with the addon, headless | The module reaches nothing outside Anka World and names no place; shaders parse; a foreign shader can include both libraries. From the fixture records of the same buildings: every pane is framed on four sides, lapped, left clear and reaches back to its band; leaves get thresholds; sliders get one stile and pull; a style changes sizes; the moved villa's members land within 2 mm of the rigid motion of the original's; fittings, lights, the dusk sequence and hidden sections count correctly. Breaking the jamb, the winding or the "away" rule on purpose each failed it. |
| [buildings.gd](../godot/tests/buildings.gd) | A project with records, headless | The adapter reads the real records, hangs frames and fittings for every section, reports the documented `counts()` keys, follows day, night and rain, forgets hidden and freed sections, lays wall coordinates only on a surface of the recorded size and stands aside without records. |

The existing headless suite (`godot/check.mjs`) passed on a scratch copy that skipped only the engine pin check and added the two Godot tests above. The pin check fails in this branch by design until the module is upstreamed and the lock refreshed.

## Cost

Apple M2 Mac mini, Godot 4.7.2 Forward+ Metal, 1280 × 720 offscreen, one serial run per configuration with nothing else running. Milliseconds per unpresented frame of the static scene, for comparing configurations on this machine. They are not a frame rate. Full table in [cost.md](../records/runs/engines/architecture-detail/cost.md).

| | Before | Pass off | After | Economy before | Economy after |
| --- | --- | --- | --- | --- | --- |
| Mean of 22 fixed views | 10.27 | 10.34 | 11.08 | 7.39 | 8.12 |
| Mean of 4 moving passes | 13.14 | 13.12 | 14.36 | 10.80 | 12.10 |

- Fixed views cost 0.25 to 1.46 ms more. Moving passes cost 0.93 to 1.62 ms more, the most on the night drive where the most entrance lights are in range.
- A view gains 6 to 23 draw calls and 4,000 to 28,000 primitives. All frames in the slice together are 28,790 solids and 254,312 triangles, drawn to 240 m, with stiles and pulls to 70 m. Nothing new casts a shadow.
- Building frames and fittings takes about 275 ms in total across the eight sections that have them, when each first loads. Preparing all 175 sections took 3.9 to 4.3 s with the pass and 3.8 to 4.1 s without, which is inside the run-to-run spread.
- Generated data grows by 968,530 bytes of records (97,347 gzipped) and 1,079,435 bytes of wall coordinates. No texture, model or sound was added.
- `--economy` shortens the frame, fine and light ranges. It costs about the same on top of the cheaper scene.

## Reuse, provenance and what is invented

**Reused:** the baked massing and its streaming, the interior-mapped rooms and their three CC0 panoramas, the scanned CC0 white stucco already in the [asset notices](../DATA.md), the environment field for sky share and occlusion, the engine's own sky radiance and lights, and the capture harness. No asset, texture, dependency, download or hosted service was added, and nothing was spent.

**Reuse review.** Godot has no opening or frame generator; CSG is not meant for thousands of runtime members. A reflection probe per building was rejected on cost for 383 lots, in favour of the sky the engine already provides plus the existing panorama. Decals for joints and stains were rejected as flat overlays that ignore block edges. Swapping the baked glass for modelled window assets was rejected because the browser builders are the one definition of these buildings and nothing in the existing catalogue matches their parametric openings. No external asset catalogue was searched beyond what the repository already registers.

**Hand-authored:** the survey rules, the frame recipe, the wall and pane functions, the fitting, and every size in the style pack.

**Measured, inferred, invented.** Pane positions, reveal depths, bands and door leaves are measured from the baked geometry. Frame sizes are inferred from common aluminium window-wall practice: the 34 mm meeting stile sits between a published 1.125 in minimal interlock and a 2.9 in standard one ([Western Window Systems, minimal](https://westernwindowsystems.com/latest-news/minimalism-to-scale) and [Series 7600](https://westernwindowsystems.com/our-products/series-7600-multi-slide-door)). Plaster panels of 3.6 m by one 3.21 m storey are 11.6 m², inside the 144 sq ft (13.4 m²), 18 ft and 2.5:1 limits that trade sources attribute to ASTM C1063 ([Walls & Ceilings](https://www.wconline.com/articles/88949-preventing-cracks-in-stucco), [a summary of Portland Cement Association guidance](https://hgtv.com/design/remodel/mechanical-systems/controlling-cracks-in-stucco-exteriors)); the standard itself was not read. Which panes slide, which houses are away, where a streak falls and the fitting's design are invented from stable seeds. No photograph of a Malibu address was fetched, traced or stored, and nothing here documents a real building. The [reality register](reality-sources.md) is unchanged.

## Limits and open ends

- **Where buildings meet the ground** gets only the plaster's splash and dust band on top of the existing ground stain. There is still no plinth, drip edge, planter kerb or paving joint geometry at the foot of a wall. This is the largest remaining item from the brief.
- Members are boxes: no gaskets, beads, weep holes or curved profiles. The set-in depth is the 50 mm projection, not a reveal cut into the wall.
- Reflections are sky above the horizon and a panorama below it. Glass does not reflect the street, trees, cars or the player.
- Entrance lights cast no shadows, so their light crosses thin walls within its 6 m reach. Sliders do not open. There is one fitting design and no garage doors, house numbers or letterboxes.
- Weathering is a rule per block. It does not know which wall faces the sea or what overhangs it.
- A section with more than one wall surface (only the pier section today) gets no wall coordinates and draws the plain finish. Balcony rails, roofs and parapets are as they were.
- The café and the beachfront studio build their own geometry and were deliberately left alone.

**Not verified here:** any hardware other than this Mac mini; the signed package and its installer; real-time shimmer of thin members beyond what stills at 1 m and 10 m steps show; the browser game's test suite and production build, which this branch does not touch (`src/` is unchanged and `godot/facade.mjs` still reads `src/windowStudy.js` as before).

## Integration notes

These belong to whoever assembles the build; nothing below is done in this branch.

1. Add the build step after `facade` in `godot/build.mjs`: `node godot/architecture.mjs <project>`. It needs `data/world.json` and the section files and takes about two seconds.
2. Upstream `godot/malibu/addons/anka_world/architecture/` to Anka World and refresh `godot/anka-world.lock.json`. Until then `godot/engine.mjs` reports the snapshot as changed.
3. In `godot/check.mjs`, copy `data/architecture.json` and `data/architecture/` into the test project and add `anka_architecture` and `buildings --expect-records` to the Godot test list, and `node godot/tests/architecture.mjs <project>` to the Node tests. `buildings.gd` and `plaster.gdshader` are found under `res://malibu/` there, so the module list need not change.
4. Package check: `scenery.buildings.counts()` as tabled above. In the full Malibu build expect `runs` 1376, `panes` 9164 and `fittings` 176 once every section has loaded.

## Reproduction

From the repository root, with `PROJECT` a disposable copy of a generated project and `GODOT` the 4.7.2 binary. Use an isolated `HOME` for every Godot run.

```sh
cp godot/malibu/scenery.gd godot/malibu/buildings.gd godot/malibu/plaster.gdshader "$PROJECT/"
cp -R godot/malibu/addons/anka_world/architecture "$PROJECT/addons/anka_world/"
node godot/facade.mjs "$PROJECT"
node godot/architecture.mjs "$PROJECT"

node godot/tests/architecture.mjs "$PROJECT"
"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/anka_architecture.gd"
"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/buildings.gd" -- --expect-records

mkdir "$OUT" && cp records/runs/engines/architecture-detail/poses.json "$OUT/"
"$GODOT" --audio-driver Dummy --path "$PROJECT" --script "$PWD/godot/tests/architecture_views.gd" \
  -- --capture-trial "$OUT" --pace            # add --no-architecture or --economy
```

On a locked display add `--offscreen -NSAppSleepDisabled YES` after `--pace`. For the "before" set run the same capture on a copy that has not been patched. `node godot/tests/architecture.mjs --write` renews the fixture when the survey rules change on purpose.

## Integration

The game pins the Anka World architecture and weather modules at aff3cc0.
The native builder derives section records from the cached geometry after
compiling the façade. The headless runner stages the resulting records and
checks them against the source project. The signed package contains 394
data files including 24 nested architectural sections. The station and
studio use the separate [shelter adapter](street-shelter.md).
