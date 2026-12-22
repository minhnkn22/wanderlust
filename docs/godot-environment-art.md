# Native Malibu environment art, first pass (M3)

Integrated on 21 December 2026 in Wanderlust PR #45 and Atum World
PR #3 (engine revision 1480c48). The initial integrated native suite
passed 48 entries. The signed Mac package and field validation are
described below. Both draft branches remain unmerged.

This pass makes native Malibu's landscape, vegetation and indirect light read
as one place at walking and driving scale: plants darker than the soil they
stand on with shade and litter beneath them, hillsides that read as chaparral
over pale dry ground, and built things that sit in the sky and canopy shade
around them. M2's sun, sky, exposure, tone mapping and shadow settings are
untouched.

Evidence is in `records/runs/engines/environment-art/`. Start with
`midday.jpg`: M2 on the left, M3 on the right, same poses, same hour.

## Audit of M2 at 13:00

Sixteen stations were surveyed ahead, toward the hill and toward the ocean,
then five close poses. What was wrong, in order of how much of the screen it
spoiled:

1. Vegetation was as bright as the ground. Measured on the verge view, a
   sunlit shrub had 0.96 of the luminance of the sunlit soil beside it. The
   cards are lit by rounded, upward normals and a backlight term and cannot
   shade themselves, so every plant was evenly pale and milky.
2. Nothing was grounded. Cards cast thin crossed stripes instead of a pool of
   shade. There was no darkening at the foot of a shrub, wall, fence or
   building. Screen-space occlusion was on but, correctly, barely touches
   surfaces in direct sun.
3. The roadside ground was one saturated orange-tan from a single path scan
   at one scale, from the kerb to the hill.
4. The beach away from the swash is flat and even. Not addressed here.

## Real references

Checked against openly licensed photographs. Files are kept outside Git in a
scratch folder and are not in any build; only their sources are recorded.

| Source | Licence | What it was used for |
| --- | --- | --- |
| Wikimedia Commons, `File:Trailer in Malibu mountains - panoramio.jpg`, bahniuk | CC BY 3.0 | Midday sun on dry ground with shrubs and an oak. Shrubs are 0.28 and the oak 0.36 of the sunlit soil's luminance, with near-black interiors and a hard dark patch beneath each plant. The photograph looks strongly processed, so its soil saturation was not copied. |
| Wikimedia Commons, `File:Welcome to Malibu, (Californie).jpg`, Pierre André Leclercq | CC0 | Pacific Coast Highway verge under overcast. Scrub reads as dark masses with no directional pools, which is why canopy shade is weighted by the weather. |
| Wikimedia Commons, `File:Saddlepeak malibu by Don Ramey Logan.jpg`, Don Ramey Logan | CC BY-SA 4.0 | Downloaded, not analysed. |

Measured the same way on the verge view (linearised luminance of a shrub over
the bare soil beside it): M2 0.96, M3 0.61, the reference 0.28 to 0.36. M3
moves about half way. See the limits.

The existing project sources in `docs/reality-sources.md` (elevation, land
cover, orthophoto, material scans) are unchanged and still drive the terrain.
No new asset was added.

## Reuse review

| Option | Result |
| --- | --- |
| Godot SDFGI (cascaded global illumination) | Tried on the M2 build. Metal reported `depthAttachmentPixelFormat is not valid and shader writes to depth`, card foliage got black wedges, walls dithered and the scene darkened. Rejected. Cards have no volume for a distance field to find. |
| Godot SSAO and SSIL | Already on in M2 (SSIL off in economy). Kept as they are. They cannot see a canopy from below or reach more than a metre, and they rightly leave sunlit surfaces alone. |
| VoxelGI, LightmapGI | Need baked, static, unwrapped geometry per place. The sections are streamed runtime glTF with no second UV set, and a bake per place breaks the data-only second location. Not tried. |
| Terrain and foliage add-ons (Terrain3D, scatter plugins) | Replace the baked sections and their browser parity rather than light them. Out of scope for a lighting and material pass. |
| The engine's "Convert to ShaderMaterial" | The right idea for giving standard materials the field, but the generated shader text cannot be read from a script: `BaseMaterial3D` exposes no shader RID. Replaced by a property-based conversion that refuses what it does not cover. |
| M2's own `anka_world/lighting` follower pattern | Reused: `field.bind(material)` mirrors `rig.bind(material)`. |

What was built instead is a top-down height capture resolved into sky
visibility and canopy shade, described in
`godot/malibu/addons/anka_world/environment/README.md`.

## What changed

Reusable, in `godot/malibu/addons/anka_world/environment/` (no game, data or
asset dependency; `godot/tests/anka_environment.gd` checks that no file
reaches outside the addon):

- `field.gd` with `field_height`, `field_canopy`, `field_merge` and
  `field_resolve` shaders: the environment field.
- `field.gdshaderinc`, `foliage.gdshaderinc`: lookups for ground, other
  surfaces and card foliage.
- `grounding.gd`, `surface.gdshaderinc`: a standard material that reads the
  field.

Malibu only:

- `godot/malibu/landscape.gd`: the adapter. It classifies each baked material
  from data the bake already records (terrain, road, stripe and apron are
  ground; walls are solid structures; other lit opaque meshes are objects
  whose underside is measured; unlit and transparent decals are skipped),
  derives one crown per card plant from the chaparral card layout, sets the
  region's profile and follows the camera 24 m ahead of the eye.
- `scenery.gd`: creates the adapter if `res://landscape.gd` is present,
  registers section meshes as they are prepared, converts section solids and
  walls through `Grounding`, and binds terrain, apron, pavement and foliage.
  The foliage shader takes its light from `anka_foliage_light`.
- `main.gd`: one call per frame, `scenery.environment_sync(camera, rig)`, and
  `--capture` waits for the field after a cut.
- `ground.gdshader` template, `pavement.gdshader`, `apron.gdshader`: field
  occlusion, and the dry-soil art below.

Art decisions, all invented by eye against the references and recorded here
so they can be argued with:

| Change | Where | Value |
| --- | --- | --- |
| Leaves darker and more saturated, tips lighter than wood | `scenery.gd` foliage shader | albedo to the power 1.22, times (0.9, 0.94, 0.82), times 0.88 to 1.18 from root to tip |
| Cured grass plate stays pale straw | same | times (1.08, 1, 0.8), 0.8 to 1.05 from root to tip |
| Crossed cards are densest at the stem | same | up to half the sun and a third of the sky removed at the card's centre line near the root |
| Dry soil paler and less red, most on the trafficked verge | `ground.gdshader` | 40% desaturated, times (1.12, 1.07, 0.98), at 50% to 90% strength |
| Drifts a few metres across | same | plus or minus about 20% from two blurred lookups of the existing path scan |
| Litter and stained soil where the sky is closed in | same | down to (0.66, 0.64, 0.6) as sky share falls from 0.92 to 0.42 |
| Bounce under cover | `landscape.gd` profile | least sky share 0.2 instead of the addon's 0.1 |
| Contact also dims direct light a little | same | 0.24, the share M2 already gives SSAO |
| Wet sand mirrors less sky under cover | `ground.gdshader` | mirror times 0.3 to 1 by sky share |

Measured, inferred, invented:

- Measured: section geometry and heights (they are the baked meshes
  themselves), sun direction and overcast (from the M2 light rig), every
  number in the field's own test.
- Inferred: crowns. A card plant has no volume, so its crown is a disc at the
  card's centre whose radius is 0.3 to 0.43 of the card's width and whose
  foliage starts at 0, 0.36 or 0.52 of its height depending on the atlas
  plate. Those shares were read off the plates.
- Invented: every value in the table above, the canopy's porosity and density,
  and the 0.55 bound on low-sun shade.

## Evidence

Machine: Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal, 1280 by 720,
MSAA 2x as in the project. The Mac was shared with other heavy jobs and its
screen was locked for most of the session, so timings are comparisons between
two builds in the same conditions and not frame rates. See the limits.

| File in `records/runs/engines/environment-art/` | Content |
| --- | --- |
| `midday.jpg` | Verge, agave bed, hillside, sidewalk wall, driver's view and beach at 13:00, M2 and M3 |
| `hours.jpg` | Verge at 17:12, hillside at 09:00, wall at 08:00, verge in rain |
| `walk-pass.jpg`, `drive-pass.jpg` | Six of eleven frames along 25 m of verge and 300 m of road, M3 |
| `economy.jpg` | Verge, hillside and wall with `--economy` |
| `report-m2*.json`, `report-m3*.json` | Per view: draw calls, primitives, luminance range, frames the field took to settle, sky table sample, frame time |
| `difference.txt` | Share of pixels that changed between M2 and M3 per view |
| `addon-lab.jpg`, `addon-lab.log` | The addon alone in its two synthetic places, with the numbers it checked |
| `poses.json` | The poses, in road coordinates at a station |

Checks run on the candidate build:

| Check | Result |
| --- | --- |
| `godot/tests/anka_environment.gd` (headless, addon) | passed |
| `godot/tests/anka_environment_views.gd` (Metal, addon, two places) | passed |
| `godot/tests/landscape.gd` (headless, adapter; cards at the origin and moved, sloped and reordered) | passed |
| `godot/tests/environment_views.gd` (Metal, Malibu, 10 views and 2 passes; fails on a flat frame or an undrawn sky table) | completed on M2 and M3, normal and economy |
| `node godot/tests/terrain.mjs` | passed; generated ground shader still deterministic |
| Existing headless tests against the candidate: materials, lamp_glow, visual_light, visual_light --economy, footing, gameplay, locomotion, sand_tracks, anka_lighting, home, coast_access | all exit 0 with no script errors |
| Full game scene on Metal for 45 frames with an isolated profile | no errors |
| Converted materials with the field unbound against M2 (`--no-field`) | wall view: 0.08% of pixels differ by more than 12 levels of 255, none by more than 30 |

The initial art study preceded the assembled native and Mac checks.
See the integrated results below.

### Cost

Frame time, milliseconds per unpresented frame over 90 frames at a fixed view
and 132 frames along a pass:

| View | M2 | M3 | M2 economy | M3 economy |
| --- | --- | --- | --- | --- |
| Verge | 20.5 | 16.2 | 12.2 | 11.7 |
| Agave bed | 17.5 | 15.5 | | |
| Wall | 15.1 | 12.6 | 10.2 | 9.9 |
| Hillside | 11.4 | 11.1 | 8.7 | 8.6 |
| Driver's view | 14.6 | 14.0 | | |
| Verge, rain | 11.9 | 11.8 | | |
| Driving 300 m | 18.7 | 18.2 | | |
| Walking 25 m | 13.5 | 14.5 | 12.1 | 11.9 |

M3 is not faster than M2. The two were run one after the other on a machine
whose load changed between runs, and the spread between repeat runs of the
same build was larger than any difference here. What the table supports is
that M3 adds no cost that shows above that noise, moving or still, in either
mode. Draw calls and primitives in the main view are identical in every view
(for example 1,748 calls and 1,451,677 primitives on the verge).

Other costs:

- Field passes, measured on the addon alone by drawing each pass 24 times
  over and subtracting an idle frame (`anka_environment_views.gd -- <dir>
  --cost`, in `addon-lab.log`). Near level, 1024 texels: the whole resolve
  5.05 ms, spread over six frames at about 0.85 ms each; each of the three
  height captures 0.43 to 0.46 ms; the join 0.43 ms. Far level, 512 texels:
  resolve 0.71 ms, captures 0.22 ms, join 0.11 ms. Those are forced frames on
  the locked, loaded machine; the same passes on an unlocked screen earlier
  in the session measured 4.8 ms, 0.16 to 0.19 ms and 0.10 ms for the near
  level and 0.43 ms for the far resolve. The lab's captures hold a handful of
  meshes. Captures of the real Malibu scene, with 2,007 instances, were not
  timed separately and are only bounded by the frame times above.
- A fixed view settles in 17 frames (13 in economy). Nothing is drawn while
  the camera stays inside a snap step and the sun is still.
- Load: deriving 136,425 crowns from 372,799 cards took 222 to 296 ms of a
  section preparation that took 3.5 to 4.2 s on a quiet machine. 2,007
  capture instances are registered. 62 standard materials are converted into
  5 shader variants.
- GPU memory, inferred from formats and not measured: about 75 MB for both
  levels, about 19 MB in economy.

## Reproducing

```sh
M3=$HOME/Wanderlust-native/M3-environment     # disposable, outside Git
SRC=$HOME/Wanderlust-native/Atmosphere-8ac3f69/MalibuOne
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p $M3/home $M3/out-m2 $M3/out-m3
cp -cR $SRC $M3/base && cp -cR $SRC $M3/cand

# Stage the branch into the candidate: generated shaders, scripts, addon.
mkdir -p $M3/gen/data
node godot/apron.mjs $M3/gen && node godot/pacific.mjs $M3/gen/data $M3/gen     # Node 24
cp $M3/gen/ground.gdshader $M3/gen/apron.gdshader $M3/cand/
cp godot/malibu/{scenery.gd,main.gd,landscape.gd,pavement.gdshader} $M3/cand/
rm -rf $M3/cand/addons && cp -R godot/malibu/addons $M3/cand/addons

cp records/runs/engines/environment-art/poses.json $M3/out-m2/ && cp $M3/out-m2/poses.json $M3/out-m3/
for pair in "base out-m2" "cand out-m3"; do set -- $pair   # bash; zsh needs ${=pair}
  HOME=$M3/home $GODOT --path $M3/$1 --audio-driver Dummy \
    --script $PWD/godot/tests/environment_views.gd -- --capture-trial $M3/$2 --pace \
    -NSAppSleepDisabled YES
done
```

Every run uses an isolated `HOME`, so no player profile is read or written.
Add `--economy` for the economy profile, `--no-field` to see the converted
materials alone, `--field` to save the near level, `--only id,id` for a
subset.

`environment_views.gd` draws into its own viewport, forces one frame at a
time with the engine's render loop off and ticks an idle step before each. It
therefore works on a locked or sleeping Mac, where a window gets no drawable,
its viewport is left undrawn and every looped frame waits about a second.
`-NSAppSleepDisabled YES` is a Cocoa argument-domain switch for that one
process; without it a locked Mac also starves the renderer of GPU time.
Nothing is written to user defaults. Pixel values from this path matched the
earlier on-screen captures of the same poses exactly.

## Limits

- Half way to the reference. Shrubs are 0.61 of the soil's luminance against
  0.28 to 0.36 in the photograph. More shading on three crossed quads starts
  to look like soot; the rest needs denser plant geometry.
- Sunlit walls and sidewalks change little, as they should: sky occlusion
  mostly dims ambient light. The wall view at 13:00 shows it. Built contact
  reads in shade and at the foot of planting, not as a dark line in full sun.
- At a low sun the canopy's shade pools are soft blobs over the card stripes
  the shadow map still draws, and the wall view at 08:00 shows faint mottling
  on the sidewalk where that shade crosses open ground. The cause is the
  engine coupling described in the addon's limits.
- The reef scan and glass keep their M2 materials. The reef is relit every
  frame through its standard material and was left alone.
- The beach away from the swash is unchanged apart from less mirrored sky
  under cover.
- After a cut the field appears over about 17 frames. There is no fade, so a
  teleport shows a brief change in shading. `--capture` waits for it.
- People, the car and traffic are not in the field. A parked car throws no
  field shade and sits in none.
- Crowns are derived at load from the card layout of `src/chaparral.js` and
  `src/habitatShape.js`. If that layout changes, `godot/tests/landscape.gd`
  must change with it.
- Soil tone is judged from one processed photograph of the mountains, not a
  calibrated one of the coastal verge.
- Performance is a same-machine comparison under changing load. No frame
  rate is claimed. A quiet, unlocked run on representative hardware is still
  owed before one is.

## Remaining directions

1. Vegetation volume: more and smaller cards or shell meshes for the nearest
   ring of shrubs, so interiors go dark from geometry and not from a multiply.
2. Ground cover: scattered stones, dry stems and leaf litter as instanced
   detail within about 30 m, using the field's litter mask for placement.
3. Shore: dry-sand relief and wrack lines above the swash, rock and riprap
   materials, and the reef scan on the field.
4. Far hills: the far level's occlusion is in, but distant vegetation is
   still painted into the terrain. It wants a matching darker cover tone.
5. Thin walls and fences: a dedicated edge capture, or a finer near level.
6. Bake crowns at build time (`godot/build.mjs`), removing the load cost and
   the dependency on card layout at run time.
7. A fade when the field first appears after a cut.
8. Move the standard `--capture` path to forced frames, so `verify_views.py`
   evidence can be produced on a locked or headless-display machine.

## Integrated M3 build

Atum World 1480c48 supplies the environment field, offscreen capture and
comparison lab. The Malibu adapter is staged in the headless runner, with
the two new headless tests. The signed Mac app uses the M2 source cache,
rebuilds the ground, apron, route and footing and includes the pier crossing
fix. All 15 standard views passed the image and metric checks in a locked
session with offscreen rendering. See [packaged measurements](../records/runs/engines/environment-art/packaged.json).
These forced draws are not a presented frame rate. The camera waits for
both field levels after each fixed cut. Ordinary gameplay remains live
and can still show the initial delay described above.


## Integration review

Inspected the charger, afternoon and night café walk, low-sun forecourt
and counter against M2. The largest reduction is under the pump canopy.
The lit pavement beyond it, signs, menu, counter and pump faces remain
readable. The night apron is also darker. The field can attenuate lamp
light as well as sky light, so this still needs a live night playtest.

The field is enabled only on Forward+. Other rendering methods use
the unbound fallback and have not been tested on hardware. The standard
Forward+ capture now fails if the adapter is absent, no crowns or converted
materials were registered, or no captures ran. Use verify_views.py with
--require-landscape for this build. Earlier captures lack these counters.

The engine pin is a draft. Before merging, verify ancestry on engine main
and refresh the pin if the upstream commit changes. See docs/atum-world.md.

The checked Mac export passed all 15 captures with 136,425 crowns, 2,007 registered objects and 62 converted materials. The additional m2 and m3 café pairs are retained in records/runs/engines/environment-art. The older metrics file without field evidence fails the stricter validator.
