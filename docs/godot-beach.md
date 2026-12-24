# Dry sand, the tide line and what the sea leaves in the native build (M3)

The third visual pass of M3, after
[godot-environment-art.md](godot-environment-art.md) and
[godot-vegetation.md](godot-vegetation.md). It starts from `188d5a0` and
changes the beach above the water: the loose dry sand, the face down to the
last tide's line, and what lies along that line. The sea, the wet sand and the
foam are as
[godot-shore.md](godot-shore.md) and [living-coast.md](living-coast.md)
left them.

**Since 24 December 2026** the dry sand is [scanned](godot-sand.md): the drawn
relief, its ruts and its ripples described here are gone, and Atum World
still has them for places without a scan. Tones, tide line and deposits are
as below.

Evidence is in `records/runs/engines/beach/`. Start with `midday.jpg`,
`tide-zone.jpg` and `low-sun.jpg`: before on the left, after on the right,
same poses, same hour, Carbon Beach and the beach by the pier.

## What was wrong

1. Dry sand was a scan of coarse gravelly ground tiled flat. It read as a
   brown gravel car park: no footprints but the player's, no hollows, no
   relief at a low sun.
2. It was too dark and too red. Dry sand measured 181, 165, 140 at midday
   against about 241, 232, 206 in a photograph of Surfrider in open sun.
3. Dry and damp sand were nearly one tone. Damp over dry luminance was 0.86
   to 0.88 where photographs give 0.5 to 0.7, so there was no visible line
   where the last tide stopped.
4. Nothing lay on the beach. A Malibu beach has a wrack line of kelp and
   eelgrass, its broken pieces, pebbles on the face, driftwood at the back.
5. Nothing showed that anyone but the player had been there, or that a
   lifeguard truck drives the back of the beach every day.

## References

Ten openly licensed photographs from Wikimedia Commons were studied and
measured. They are kept outside Git and are not redistributed. Nothing in
the build is derived from their pixels.

| Photograph (Commons file name) | Author | Licence | Used for |
| --- | --- | --- | --- |
| Malibu beach and pier 2012 01, 05 and 11 | Mike Peel | CC BY-SA 4.0 | Surfrider beside the pier: dry tone, the damp face, the line between them, trampling. |
| Sanderlings on beach - Malibu Lagoon | Brett Morrison | CC BY 2.0 | Damp sand close up under cloud, fines on the line. |
| Malibu Lagoon State Beach 2019 | Steven Lek | CC BY-SA 4.0 | Wrack heaps and driftwood at the back of the beach. |
| Lifeguard tower 12 at Zuma Beach side elevation 2014 | Junkyardsparkle | CC0 | Dry trampled sand at midday, vehicle ruts. |
| Late Afternoon at Zuma Beach - panoramio | y-yoshiike | CC BY 3.0 | Trampled sand and ruts at a low sun. |
| The Malibu Pier from Surfrider Beach - panoramio | Darin R. McClure | CC BY 3.0 | The beach this pass's second place stands on. |
| Malibu Beach - panoramio | David Balmer | CC BY 3.0 | Dry sand above a damp band from the road. |
| Beach Scene at Malibu Lagoon - Greater Los Angeles, CA - USA - 03 | Adam Jones | CC BY-SA 2.0 | Dry sand at a low sun. |

What they show and this pass acts on:

- Dry sand on these beaches is pale and nearly neutral: red over green 1.09
  to 1.22 and blue over green 0.75 to 0.77 in linear light at midday.
- Damp sand is 0.5 to 0.7 of dry sand's luminance (0.59 beside the pier) and
  wet sand about 0.48. The change from damp to dry happens within a pace.
- Every square metre of dry sand people can reach is churned into hollows.
  At midday they are faint. At a low sun each is a pool of shadow.
- The upper limit of the last tide is a scalloped line. Wrack lies along it
  in heaps metres apart with its broken pieces between them, not in a
  continuous band.
- Vehicle ruts run along the back of the beach, parallel to the road, in
  pairs, and are trampled out where people cross them.

## Reuse review

| Option | Result |
| --- | --- |
| The existing sand scans (Coast Sand 02 and 04, Damp Beach Sand) | Reused for colour and grain. On dry sand the scan's coarse pattern is kept at a small share so the grain stays without the gravel. |
| The existing `aerial_rocks_02` scan | Reused for pebbles and cobbles, as the vegetation pass used it for stones. |
| `Debris.stone` from the vegetation addon | Reused for pebbles and cobbles. |
| The environment field (`addons/anka_world/environment`) | Reused for ground height, slope and shade under everything on the sand. |
| The vegetation addon's cover layers | Not reused for deposits. Cover is placed by a mask of what the ground is. Deposits are placed by height above the sea, which the mask does not know. The cell hashes and the dither are shared. |
| A scanned footprint or trampled-sand material from a free library | Not used. A tiled scan repeats every few metres on an open beach and its prints never overlap the way the player's do. It would also add to the download. |
| Godot decals for prints, ruts and wrack | Not used. Thousands of decals over a beach cost more than one lookup in the ground shader, and Forward+ limits how many may overlap. |
| Scanned kelp and driftwood models | Not used in this pass. No model was found whose licence and size had been checked, and heaps seen from standing height read well from a baked picture. Worth a later pass for a few pieces at the player's feet. |
| Tessellated or displaced sand | Not used. The terrain is a streamed mesh sampled every half metre, the collision and the footing tests are measured on it, and displacement would move the ground under grounded feet. |

No asset was added. The download does not grow: the relief and the wrack are
drawn on the graphics card when the scene loads (17 to 20 ms once in isolated runs, 57.5 ms in the first signed contact build)
and held in memory.

## What changed

Reusable code is in `godot/malibu/addons/anka_world/shore/` and knows no
place, datum or game. Its own description is the
[README in that folder](../godot/malibu/addons/anka_world/shore/README.md).
Malibu's levels, wind, ways onto the sand and layer recipes are
`godot/malibu/coast.gd`. The beach block of
`godot/malibu/ground.gdshader` decides where each kind of sand is.

### Dry sand

- **Trodden relief.** A 9.6 m square of sand walked on by 340 short runs of
  steps, old ones soft and wide, fresh ones crisp, each overwriting what it
  lands on, 6 cm from lowest to highest. Two turned copies are traded over a
  few metres so no print repeats along the beach.
- **Where people walk.** Trampling is heaviest in corridors seaward of the
  two ways onto the sand (the dune trail at station 15339 and the rail
  opening at 17865), wanders elsewhere, thins toward the road and all but
  stops below the tide line, where the sea wipes it.
- **Wind ripples.** Where sand is dry, open to the sky and little walked,
  forking ripples 7.5 cm apart lie across the sea breeze (from 250°). They
  fade under cloud and beyond 14 m, where they are smaller than a pixel.
- **Light.** A print's shadow turns the surface away from the sun instead of
  darkening it, so shadows keep their skylight. At midday prints are faint
  and at 17.3 h each is a pool of shade, as in the photographs.
- **Tone.** Dry sand is paler, less red and far more even. The scan's own
  blotches are kept at about a quarter.
- **Ruts.** A fresh pair of tyre ruts and an older, softer pair run along
  the back of the beach 20.6 m and 23.4 m from the road, swinging a metre or
  so as a driver does, with tread in the fresh pair.

### The tide zone

- **Levels.** Heights are metres above still water (y = -5.20 since the
  [real heights](godot-coast-heights.md), -2.40 before). The flat back of the
  beach was at 2.29 m and is at 5.1 m now. The last tide's line is at 1.6 m and
  wanders 0.16 m either way over 8.5 m of beach. The swash the sea already
  draws reaches about 1.25 m.
- **Face.** Above the line the face dries to nearly the dry tone but stays
  packed and unmarked. Below it sand is damp: darker, richer, a little
  glossier. Below that the existing wet sand and foam are untouched.
- **Marks.** Thin cusped arcs lower on the face, one for each wave that
  reached that far, a finger wide whatever the slope.
- **Deposits.** Seven layers, each a band of height: wrack heaps on the
  line, older grey heaps near the berm, broken pieces and shell chips along
  the line, pebbles and cobbles in drifts on the lower face, half shells
  above the line, driftwood at the top of the face. What lies below the line
  is wet, and rain wets everything.

### Switches

- `--no-shore` leaves the whole pass out. Ten views then differ from
  `188d5a0` by at most 9 pixels of 921,600, each by one level.
- `--no-deposits` draws the sand without what lies on it.
- `--economy` uses half-size squares, no parallax, no print shadows, half
  the deposit reach and no deposit shadows.
- A headless run, or a build without `coast.gd`, draws the beach as before.

## Measured, inferred and invented

| | |
| --- | --- |
| Measured | Still water, the beach profiles and the two ways onto the sand come from the existing survey and route data. Tone and damp over dry were measured on the photographs and on frames. |
| Inferred | The height of the last tide's line, from where the survey's face steepens and from the swash the sea draws. The breeze direction, from the prevailing afternoon wind on this coast. Rut lines, from photographs of Zuma. |
| Invented | Every print, ripple, heap and stone. Their sizes, numbers and tones were set by eye against the photographs. No beach survey or species count backs them. |

## Evidence

All on an Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal, 1280 by 720,
in a disposable copy of the generated project, frames forced one at a time
into a viewport as `environment_views.gd` describes. The numbers below are
in `measurements.txt` and the `report-*.json` files.

| File | Shows |
| --- | --- |
| `midday.jpg` | Carbon and the pier beach at 10.5 h, standing and looking down. |
| `tide-zone.jpg` | The face, the line, the damp sand and the wrack at both. |
| `low-sun.jpg` | Both at 17.3 h: prints, ripples, ruts, the line. |
| `rain-and-wrack.jpg` | Rain at both, and the wrack line close. |
| `ruts-distance-wrack.jpg` | Ruts at midday, both beaches from the road, a heap close, sand close at a low sun. |
| `motion.jpg` | Three passes, first, middle and last frame: along Carbon at a low sun, along the pier beach at midday, along Carbon's tide line. |
| `economy.jpg` | The economy profile before and after. |
| `footprints.jpg` | The full game with the player walking at both beaches (`living_coast.gd`). |
| `diagnostic.jpg` | The sixteen pictures `coast_views.gd` measures. |
| `addon-lab.jpg`, `addon-lab.log` | The addon alone in two made-up places: the baked squares, the plates, level, trodden and rippled ground, and the band test. |

### Tone and the dry and damp diagnostic

`godot/tests/coast_views.gd` looks down at dry sand and at the damp face at
both ways onto the sand, with the pass on and off (`coast.json`).

| Station, 10.5 h | Damp over dry before | After | Dry red over green | Dry blue over green |
| --- | --- | --- | --- | --- |
| 15339 (Carbon) | 0.86 | 0.58 | 1.22 → 1.16 | 0.68 → 0.80 |
| 17865 (pier) | 0.88 | 0.61 | 1.21 → 1.15 | 0.72 → 0.81 |
| Photographs | | 0.5 to 0.7 | 1.09 to 1.22 | 0.75 to 0.77 |

Dry sand's luminance rose from 0.39 to 0.47 at Carbon and from 0.41 to 0.49
at the pier. At 17.3 h damp over dry is 0.64 at Carbon and 0.38 at the pier,
where the damp probe is in shade.

### Motion

Each pass was drawn by both builds. Frames 5 cm apart (`carbon-creep`,
`pier-creep`) differ less after than before, mean absolute level 17.6 → 10.3
and 7.5 → 5.2 over the lower half of the picture, because even sand shimmers
less than a gravel scan. Nothing swims or pops in the stroll frames: prints
stay where they are as the eye passes and the two copies of the square trade
without a visible edge.

### Existing behaviour

- Player footprints (`living_coast.gd` on Metal, `living_coast.py` figures):
  pixels changed by the prints 6178 → 6138 at Carbon and 6100 → 5919 at the
  pier, control 0 in all four. The brush and palm checks of that script
  report the same figures on both builds in this locked-Mac session and are
  not a result of this pass.
- `sand_tracks`, `coast_access`, `flora`, `landscape`, `anka_vegetation`,
  `anka_environment` pass headless on the candidate, and
  `anka_vegetation_views` on Metal.
- The shore gate (`tests/shore.gd` against the committed reference) passes.
  Edge 1.97 → 2.50 and 1.74 → 2.18, water unchanged, return edge 1.80 →
  3.61 and 1.72 → 3.69, sand 1.28 → 11.10 and 1.60 → 10.64 against a limit
  of 12. See Limits.
- The relief is light, not shape. Terrain, collision, `beach_y`, footing and
  saves are untouched, and no saved value was added.

### Cost

Milliseconds per forced, unpresented frame, for comparing two builds on one
machine. Not a frame rate. Fixed views are the mean of two runs.

| View | Before | After | Without deposits | Economy before | Economy after |
| --- | --- | --- | --- | --- | --- |
| carbon-walk | 14.57 | 16.51 | 15.92 | 11.52 | 12.96 |
| carbon-near | 10.96 | 13.29 | 12.79 | 8.20 | 9.99 |
| carbon-low | 12.65 | 14.32 | 13.60 | 9.64 | 10.75 |
| carbon-line | 14.07 | 15.63 | 15.16 | 11.25 | 12.64 |
| carbon-wrack | 11.46 | 13.23 | 12.69 | 9.01 | 10.27 |
| pier-walk | 9.51 | 10.60 | 10.09 | 6.85 | 7.83 |
| pier-near | 9.18 | 10.68 | 10.25 | 6.44 | 7.65 |
| pier-low | 11.03 | 12.09 | 11.68 | 8.54 | 9.69 |
| pier-line | 9.72 | 10.82 | 10.61 | 7.05 | 8.47 |
| pier-wrack | 9.93 | 11.55 | 10.94 | 7.19 | 8.72 |

The pass costs 1.1 to 2.3 ms a frame where sand fills the view, of which
deposits are 0.2 to 0.6 ms. The vegetation pass cost 2.2 to 3.1 ms. Moving
passes, same run order in both builds: 7.86 → 8.13, 11.38 → 12.89 and 8.06 →
8.26 ms in the full run, and 15.41 → 17.05, 10.96 → 11.32 and 14.53 → 16.15
ms in the shorter one. The two orders differ in what was already streamed,
so compare within an order only.

The main pass submits 184,996 extra triangles across seven layers
(49,764 in economy). Including shadow draws, the signed contact build
reported 284,284 extra primitives in the Carbon view. Each empty
slot collapses to a point. The shore gate's median frame, same session: 17.57
→ 18.65 ms at the pier and 12.72 → 14.01 ms at Carbon.

What the cost is made of, from ablations at `carbon-near` during the work:
the trodden lookups 0.8 ms, the ripple lookups 0.4 ms, the rest of the beach
block 0.3 ms. Integer-hash noise cost 0.3 ms a call and was replaced by a
float hash and by sums of sines. Texture format and anisotropy made no
measurable difference.

## Reproduce

Set PROJECT to a disposable copy of a generated project, GODOT to the editor
binary and OUT to an existing empty directory. Use absolute paths.

```sh
mkdir -p "$PROJECT/addons/anka_world/shore"
cp godot/malibu/addons/anka_world/shore/* "$PROJECT/addons/anka_world/shore/"
cp godot/malibu/coast.gd godot/malibu/scenery.gd "$PROJECT/"
cp godot/malibu/ground.gdshader "$PROJECT/ground.gdshader"
node godot/pacific.mjs "$PROJECT/data" "$PROJECT"

# Headless: the addon and Malibu's adapter.
"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/anka_shore.gd"
"$GODOT" --headless --path "$PROJECT" --script "$PWD/godot/tests/coast.gd"

# On a graphics card: the addon alone, then Malibu's two beaches.
"$GODOT" --path "$PROJECT" --audio-driver Dummy --script "$PWD/godot/tests/anka_shore_views.gd" -- "$OUT" -NSAppSleepDisabled YES
"$GODOT" --path "$PROJECT" --audio-driver Dummy --script "$PWD/godot/tests/coast_views.gd" -- "$OUT" -NSAppSleepDisabled YES

# Matched frames and pace. Run on an unchanged copy too for the "before".
cp records/runs/engines/beach/poses.json "$OUT/poses.json"
"$GODOT" --path "$PROJECT" --audio-driver Dummy --script "$PWD/godot/tests/environment_views.gd" -- --capture-trial "$OUT" --pace -NSAppSleepDisabled YES
```

`anka_shore_views.gd` empties nothing: give it a directory of its own.

## Limits

- The sand error is 11.1 and 10.6 of the 12-code drift budget against
  the pre-beach native AgX captures. This baseline is historical evidence.
  Evaluate future tone changes against registered photographs before
  deliberately updating it. No threshold or reference changed here.
- **Economy pays nearly as much as the standard profile**, 1.0 to 1.8 ms.
  Its saving is in memory and deposits, not in the ground shader, whose
  lookups remain. A cheaper economy path would use one copy of the square
  and no ripples. Not done here.
- The shore gate reported less texture memory after than before
  (177,289,984 → 112,803,584 bytes) in both of two runs. This was not
  traced and is not claimed as a saving.
- Frame rates were not measured. No frame was presented.
- The relief does not move underfoot: a foot does not sink into a hollow and
  the player's own prints are stamped on top of it, not into it.
- The low sun's sand is redder than the photographs (red over green 1.47 to
  1.49 against about 1.19). That is the game's evening light on any pale
  surface, which this pass did not touch. Before, it was 1.58 to 1.62.
- Wrack heaps are metres apart and few are in any one view. From a hand
  above the sand a heap can be seen to be stacked sheets.
- Deposits stand only where the environment field's near level has been
  captured (128 m across), and their own reach is 7.5 to 40 m by layer.
- Trampling corridors start at the two listed stations. A new way onto the
  sand is one more station in `coast.gd`. It is not yet read from the
  beach data.
- The tide line does not move with the hour. There is no tide in the game.
- Ruts follow the road's offset, so where the beach narrows below about
  24 m they run onto the face. Carbon and the pier beach are wide enough.
- Other people's prints are not real paths: nobody in the game walked them,
  and the crowd does not add to them.
- The browser build is unchanged. This pass is native only.

## Integrated build

Atum World 7348f33 supplies the native shore addon. Malibu keeps the
recipes, datum and masks. The integration also uses the [animated foot
contact and smoother step response](beach-steps.md). The player prints
are placed from actual skeleton samples, independent of the decorative
tread texture. Diagnostics read relief textures only when requested.

The final signed export passed three 15-view runs with the beach and
vegetation independently disabled as controls. Both beach regions changed
under the isolated switch. The cinematic six-location study passed 18
samples with camera registration against the preceding build. The
[package evidence](../records/runs/engines/beach/package.log) records
the archive checksum and the pixel checks.

Use godot/tests/mac_environment.sh with --shore. To check live footprints
run godot/tests/shore_walk.gd on the generated project with --capture-trial,
an empty directory and -NSAppSleepDisabled YES after the argument separator.
Then run godot/tests/shore_walk.py against that directory. The two walks use
different avatars and compare the same frame with prints on, off and restored.
The legacy brush control failure remains separate from these measurements.

## Remaining directions

1. A cheaper ground path for economy and for sand beyond a few metres.
2. Read ways onto the sand from the beach data, so a second region needs no
   station list.
3. A few modelled kelp and driftwood pieces at the player's feet.
4. Prints the crowd leaves, written into the same relief.
5. Foam left on the damp face by the last wave, tied to the sea's own surge.

Final regression passed 54 headless entries and the vegetation, shore and Malibu coast Metal labs on the assembled project. No live frame-rate claim.

Review follow-up: the camera grade guard passed seven focused suites after the full run. The rebuilt app passed all three 15-view checks. The final bake took 51.9 ms. See the final section of package.log.
