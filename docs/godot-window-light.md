# Malibu One window light · 22 December 2026

Base `228b079`. Branch `t3/godot-lighting-plausibility`. Lit rooms now light the street in front of them, and entrance lights cast shadows near the viewer. Both come from the opening records the [architecture pass](godot-architecture-detail.md) already keeps. Massing, glass, frames, plaster, collisions, saves, maps and the browser game are unchanged, and by day the picture is the same to the last bit.

The comparison sheets, original timing measurements and motion checks
refer to the initial experiment. See the [corrected package results](../records/runs/engines/window-light/assembly.log)
and [signed view metrics](../records/runs/engines/window-light/signed.json)
for the later build. Repeat motion and timing measurements before
applying those findings to the corrected colours.

## Colour correction after review

The initial comparison sheets and timings below use an earlier emitter.
It supplied linear ratios to an sRGB property, reducing the green and
blue channels on the street. The corrected emitter encodes once, leaving
the peak intensity unchanged. The standalone test rejected the former
conversion on both recipes. A [warm Metal probe](../records/runs/engines/window-light/warm-metal.log)
now verifies linear 4:2:1 proportions on the floor for both light types.
At one metre the spot produced (0.2159, 0.1095, 0.0545), and the area
light produced (0.2051, 0.1022, 0.0513). The white probe alone had
missed this defect.

## What the audit found

The signed-off build at `~/Wanderlust-native/Architecture-aff3cc0` was copied to a disposable folder and run offscreen on Metal with an empty profile. 108 frames were read: ten views, half of them oblique, on foot and from the road at five hours from 14:00 to 21:00, four views every twelve minutes through dusk, and 42 frames at arm's length along 14 runs. They stay outside Git. In order of what they cost the picture:

1. **Light at night goes where it should not and does not go where it should.** A row of lamp-lit rooms is the brightest thing in a night street, yet the paving, soffit and reveal in front of it stayed moonlit: the glass glowed and lit nothing. The one light that did reach the ground, the entrance fitting, had no shadow, so it lit the plinth below a door's own threshold, the sand behind a terrace edge and the ground behind shrubs and timber fins. This is the defect chosen.
2. **Frames stand out from the wall.** The baked glass is 35 to 94 mm in front of its band, so a framed opening ends in a box 85 to 145 mm proud of the wall at each end of a run. By the records, 526 of 1,376 runs also carry a leaf taller than its band, where the frame rule puts a head 20 mm past the band's edge. Fixing this means moving the glass into the wall in the source recipes. Not attempted here.
3. **The scene steps at dusk.** Between 18:12 and 18:18 the fixed house view loses 27 of 255 in mean brightness, about a third of its whole dusk range, in one tenth of an hour. It comes from the sky and sun rig, not from buildings. Recorded for the lighting owner.
4. **Day glass** read well at every angle tried: rooms dim behind a sky reflection that breaks at each pane. It still reflects no street, tree or car, as the earlier note says.
5. **Shimmer** is undecided. Over 63 frames of walking at 0.1 m steps and driving at 1 m steps, a map of frame-to-frame second differences is brightest on window walls and balcony rails, which is where thin members would crawl. Those steps are too coarse to tell crawl from parallax, and nothing here runs at display rate.

## What changed

| Part | What it does | Where it lives |
| --- | --- | --- |
| Window light | Each lit stretch of glass on the two lowest storeys becomes one light on the glass, facing out, carrying the light the panes themselves show. It warms the paving and deck in front, the soffit above and the inside of a reveal, and falls off as the window's solid angle does. | [window_light.gd](../godot/malibu/addons/anka_world/architecture/window_light.gd) |
| Entrance shadows | An entrance light within 30 m of the viewer casts shadows, so a threshold shades its plinth and fins and shrubs shade the ground behind them. | [entry_lights.gd](../godot/malibu/addons/anka_world/architecture/entry_lights.gd) |
| Rooms | The adapter keeps the seed [openings.gd](../godot/malibu/openings.gd) gives each pane when it lays out the rooms, and writes it into the run records as `room`. The street is lit by exactly the windows that glow. | [buildings.gd](../godot/malibu/buildings.gd), [scenery.gd](../godot/malibu/scenery.gd) |
| Style | Radiance by room, reach, storeys, ranges and the shadow distance. | [malibu_architecture.json](../godot/regions/malibu_architecture.json) |

In the generated Malibu project 1,905 lights stand for 18,998 m² of lit glass in eight sections, and 149 entrance lights can cast shadows.

## How it is built

**One definition of a lit room.** The glass shader decides whether a room is lit from a seed that `openings.layout` bakes into each pane's colour when a section is imported. `scenery.prepare_meshes` now hands the same points, seeds and widths to `buildings.glass`, which keeps them by pane centre until the section is attached and then fills `room` on every glass element of the section's runs. The first attempt read the pane colour stored in the baked model instead. The native game discards that colour, so the street was lit by dark windows. The run and door records on disk and `godot/architecture.mjs` are unchanged. Only the style block that travels with them grows.

**Strength is derived, not tuned.** A lit pane's radiance was measured from the shipped room panoramas, lamp colours, drapes and blinds by [room_radiance.py](../godot/tests/room_radiance.py), which mirrors the night branch of the glass shader and averages it over a pane and over the directions it is seen from. Lit rooms come out at 0.25 to 0.32 red, 0.14 to 0.17 green and 0.05 to 0.08 blue in scene units whatever the room, because drapes dominate. The style carries two steps: half lit from 0.52 and lit from 0.54. A light's energy is that radiance times the glass area over π, with inverse square falloff. Nothing else scales it.

**Two kinds of light, one flux.** The default is a spot light with a 89° cone and a cosine lobe, standing 0.35 m inside the room so that nothing on the wall is close to the source. `kind: "area"` uses the engine's rectangular area light, as large as the glass. [window_light_metal.gd](../godot/tests/window_light_metal.gd) renders one 2 m pane over a grey floor in an empty world and compares the floor with the form factor of the rectangle:

| Metres in front | 0.5 | 1 | 2 | 3 | 4 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Rectangle light, share of the analytic value | 1.06 | 1.08 | 1.07 | 1.04 | 1.04 | 0.99 |
| Cosine lobe, share of the analytic value | 1.14 | 1.14 | 1.02 | 0.96 | 0.99 | 1.08 |

The rectangle costs about ten times as much per lit pixel on this machine (see Cost), so Malibu uses the lobe.

**Night level.** Room lamps follow the level the glass is drawn with (`facade`'s `night`), in a straight line, as the shader mixes them in. Entrance lights keep their own dusk sequence.

**Shared and local.** `window_light.gd` reads run records and a style and names no place, game script or file. The seed rule and the radiance table belong to Malibu's glass shader and stay in the adapter and the regional style. A place that knows which rooms are lit writes `room` into its records directly.

### Switches and counts

- `--no-window-light` draws the architecture pass as it was at `228b079`: no window light, shadowless entrance lights.
- `--no-architecture` and a project without records are as before.
- `--economy` lights the ground floor only, to 27 m instead of 45 m, and casts no shadow.
- A style without `windows` builds no window light. Records without `room` give none.
- `scenery.buildings.counts()` gains `window_lights`, `window_glass_m2` and `window_lit`.

## Evidence

Everything is in [records/runs/engines/window-light](../records/runs/engines/window-light/README.md). Frames are 1280 × 720 from [architecture_views.gd](../godot/tests/architecture_views.gd). "Before" is an untouched copy of the generated project of the signed-off build. "After" is a second copy with this branch's scripts. Camera, hour, wave phase and weather match within each pair.

| Context | Sheet | What it shows |
| --- | --- | --- |
| Villa recipe, Carbon Beach, on foot | [villa.webp](../records/runs/engines/window-light/villa.webp) | A door at dusk and at 21:00: the threshold shades the plinth, the deck in front of the window wall is lit by it. An oblique view: the entrance light no longer reaches round the stone pier |
| Generic house recipe, 680 m west, on foot | [house.webp](../records/runs/engines/window-light/house.webp) | Timber fins and a terrace edge cast shadows; a lit room warms the sand and steps in front of it |
| Terraces and houses from the road | [road.webp](../records/runs/engines/window-light/road.webp) | Soffits over lit window walls; planting no longer glows from behind |
| Walking, 10 m in 0.25 m steps | [walk-21.webp](../records/runs/engines/window-light/walk-21.webp) | Five of 41 frames |
| Driving, 200 m in 5 m steps | [drive-21.webp](../records/runs/engines/window-light/drive-21.webp) | Five of 41 frames |
| Dusk, 17:48 to 18:36 | [dusk.webp](../records/runs/engines/window-light/dusk.webp) | Five of 21 frames a tenth of an hour apart |
| One pane over a grey floor | [rectangle.webp](../records/runs/engines/window-light/rectangle.webp) | The rectangle light and the lobe |

[pixels.txt](../records/runs/engines/window-light/pixels.txt), written by [window_light_pixels.py](../godot/tests/window_light_pixels.py), holds the numbers:

- All eight 14:00 views are identical before and after: mean and largest difference 0.
- With `--no-window-light` all 24 fixed views are identical to the untouched build, day, dusk and night.
- Dusk and night views of buildings change by a mean of 0.06 to 3.5 of 255. The pier shops do not change.
- **The picture gets darker where the entrance light used to leak.** Mean brightness falls by up to 3.2 of 255 in the house views and rises by 0.4 in the inland view, where there is more lit glass than doorway. The added window light is real but modest, because it is as strong as the glass says and no stronger.
- No moving pass gained a frame-to-frame step: the largest change between consecutive frames is 6.07 against 5.93 walking at dusk and 16.75 against 16.88 driving at night.
- Through dusk the pass adds no step of its own beyond those the old picture takes.

**Tests** ([tests.log](../records/runs/engines/window-light/tests.log)).

| Test | Needs | What it proves |
| --- | --- | --- |
| [anka_architecture.gd](../godot/tests/anka_architecture.gd) | Any project with the addon, headless | Panes without a room give no light. From the fixture's two recipes with rooms given by a rule: lit neighbours share a stretch, a dark pane or a wide pier ends it, a half-lit room is dimmer, small glass and upper storeys are passed over. Every light stands centred on its own glass, faces the way its run does, has its room's colour and carries its glass's flux, as a lobe and as a rectangle. Light follows the night level in a line. A screen passes its share. The villa moved 1.8 km and turned 2.1 rad has the same lights within 2 mm. An entrance light casts shadows to the style's range |
| [buildings.gd](../godot/tests/buildings.gd) | A project with records, headless | The adapter gives every one of 9,164 panes the room of the face centred on it and ignores a face with no width, builds the lights the module's rule says are due, follows the glass's own night level rather than the entrance lights', lets the layout go once a section is attached, and in economy keeps one storey and no shadow |
| [window_light_metal.gd](../godot/tests/window_light_metal.gd) | A GPU | Both kinds of light against the analytic rectangle, table above |
| [window_light_pixels.py](../godot/tests/window_light_pixels.py) | Three capture folders | The claims under Evidence |

Six faults were put in on purpose and each failed a test: flux without π, lights facing inward, `levels` ignored, dark panes lit, rooms following the entrance level instead of the glass, and faces with no room kept. The adapter test also found a real leak while it was written: the layout of a section without runs was never let go.

## Cost

Apple M2 Mac mini, Godot 4.7.2 Forward+ Metal, 1280 × 720 offscreen, one serial run per configuration with nothing else rendering. Milliseconds per unpresented frame, the same 26 poses as the architecture record. They compare configurations on this machine and are not a frame rate. Full table in [cost.md](../records/runs/engines/window-light/cost.md).

| | Before | Switched off | After | Economy before | Economy after |
| --- | --- | --- | --- | --- | --- |
| Mean of 14 fixed day views | 12.21 | 11.98 | 12.00 | 8.96 | 8.92 |
| Mean of 8 fixed night views | 10.50 | 10.21 | 11.16 | 7.62 | 8.20 |
| Mean of 2 moving day passes | 17.57 | 18.37 | 17.64 | 15.23 | 15.15 |
| Mean of 2 moving night passes | 11.35 | 11.75 | 12.91 | 9.10 | 10.03 |

- By day the pass costs nothing: every light is hidden.
- At night a fixed view costs 0.0 to 1.9 ms more than the same build switched off, 0.95 ms on average, and a moving pass 1.0 to 1.3 ms. Run to run, a figure moves by about 0.3 ms.
- Entrance shadows did not show in the figures. Their maps are drawn when a light first shows and kept: the saved night frames have no shadow draw calls.
- No draw call, primitive, texture, model or data file is added. Building the lights takes about 70 ms across the eight sections when each first loads.
- **Rectangle lights with shadows were the first build and cost 12 ms** in fixed night views and 17 ms moving. Without shadows, on the ground floor only and drawn to 50 m they still cost 3.7 ms. The lobe on the same terms cost 0.2 ms. Shadows to 30 m cost a further 9 ms on the lobes and 4 ms on the rectangles. Their maps were redrawn every frame (up to 5,382 shadow draw calls in one view), probably because wind-blown planting stands inside them. That cause was not isolated. The table of what was tried is in `cost.md`.

## Reuse, provenance and what is invented

**Reused:** the run and door records, the room layout and its seeds, the glass shader's own lamp constants and room panoramas, the engine's spot, omni and area lights, shadow atlas and distance fade, and the capture harness. No asset, texture, dependency or download was added and nothing was spent.

**Reuse review.** Godot 4.7.2 has `AreaLight3D`, found by asking the engine's own class list. It is the right model for a window and is kept as an option, but was too dear for a street of them here. Global illumination was not considered: SDFGI and voxel probes are not in any profile, and baked lightmaps cannot follow streamed sections and a moving clock. Emissive glass alone lights nothing in a forward renderer without them. A projected texture, a decal on the ground and an analytic term in every ground shader were rejected: none lights a soffit, a wall and a passing car alike, and the last would touch every material.

**Measured:** pane radiance, from the shipped panoramas and shader constants. The two lights against the form factor of a rectangle. Every cost. **Derived:** energy as radiance times area over π. **Invented:** 8 m reach, 45 m and 15 m fade, two storeys, the 0.35 m set-back, the 0.4 share through a screen, the 30 m shadow distance, and one light for at most 6.5 m of glass. No photograph was fetched, traced or stored. The [reality register](reality-sources.md) is unchanged.

## Limits and open ends

- **Window light casts no shadow.** It crosses a post, a shrub or a balcony slab. It lights only what faces the window and fades within 8 m, so the error is a missing shadow, not a lit far side. A budget of two or three shadowed window lights nearest the viewer, with planting left out of their maps, is the next step.
- **The pier shops, the café and the studio get no window light.** Their 15 panes have their own casings and no band, so they are in no run. The pier deck in front of a lit shop is still black.
- Storeys above the second light nothing. Their soffits stay dark.
- One light stands for up to 6.5 m of glass from its centre. Within about a metre of a long window wall the pool is brighter in the middle than a true rectangle gives, by up to 14 % on a 2 m pane and more on a longer one. `kind: "area"` is exact.
- Light is direct only. Nothing bounces, and a passing car's paint shows one highlight per stretch, not a room.
- The frame overhang and the dusk step under "What the audit found" are open.
- Entrance light shadows come from a point 0.42 m in front of the leaf. The fitting itself casts none.

**Not verified here:** any hardware other than this Mac mini; the signed package; the six-view study; frame pacing in play; the full game's own capture views with players, traffic and people; real-time shimmer at display rate.

**Other suites.** The full native headless suite exited 0 on the patched project with the pin step left out. `npm run build` exited 0. Of the 123 steps of the browser regression, 114 passed and none failed on its own account. Nine could not start because the Playwright browser this dependency tree asks for is not installed on this machine, and none was downloaded: `bayLandmarks`, `cliffLight`, `hands.test`, `cabinHands.test`, `gearHands`, `getOut`, `california.test`, `districts` and the root `check.mjs`. `src/` is untouched. The list is in [tests.log](../records/runs/engines/window-light/tests.log).

## Reproduction

From the repository root, with `PROJECT` a disposable copy of a generated project and `GODOT` the 4.7.2 binary. Use an isolated `HOME` for every Godot run.

```sh
cp godot/malibu/scenery.gd godot/malibu/buildings.gd "$PROJECT/"
cp godot/malibu/addons/anka_world/architecture/*.gd "$PROJECT/addons/anka_world/architecture/"
node godot/architecture.mjs "$PROJECT"          # carries the regional style into the records

"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/anka_architecture.gd"
"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/buildings.gd" -- --expect-records
"$GODOT" --audio-driver Dummy --path "$PROJECT" --script "$PWD/godot/tests/window_light_metal.gd" -- "$OUT" --offscreen

mkdir "$OUT/after" && cp records/runs/engines/window-light/poses.json "$OUT/after/"
"$GODOT" --audio-driver Dummy --path "$PROJECT" --script "$PWD/godot/tests/architecture_views.gd" \
  -- --capture-trial "$OUT/after" --offscreen -NSAppSleepDisabled YES   # add --no-window-light, --economy or --pace
python3 godot/tests/window_light_pixels.py "$OUT/before" "$OUT/after" "$OUT/off"
python3 godot/tests/room_radiance.py --rows     # when rooms, drapes or lamp colours change
```

## Integration

Anka World e68e5ea contains window emission and optional entrance shadows.
The game pins that revision. Regenerate architecture.json with
`node godot/architecture.mjs "$PROJECT"`. The signed Mac test uses
`godot/tests/mac_environment.sh "$BUILD" "$OUT" --architecture`
to check active window groups at night and zero at midday. Groups are
counted in visible sections, including lights beyond their fade distance.
Inspect soffit tint and crossing the 30 m shadow range on the laptop.
