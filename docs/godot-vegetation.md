# Near vegetation and ground cover in the native build (M3)

The second visual pass of M3. The first, in
[godot-environment-art.md](godot-environment-art.md), gave the ground and the
card plants shade. This one gives the plants near the eye a shape and puts
something on the ground between them.

Evidence is in `records/runs/engines/vegetation/`. Start with `midday.jpg`
and `second-setting.jpg`: before on the left, after on the right, same poses,
same hour.

## What was wrong

Every shrub and grass in the corridor is two or three crossed quads carrying
one picture of a whole plant, 136,425 of them. At walking and driving
distance that showed in four ways:

1. A plant had no inside. It was evenly lit from root to rim, and the first
   pass could only shade a card along its centre line.
2. From above, or from the driver's seat looking down at the verge, a plant
   was a cross.
3. The outline did not change as the eye moved round it, and two plants of
   one size were the same picture.
4. Between plants there was only the terrain's texture. Dry Malibu verges
   and slopes carry stones, leaf litter under the shrubs, seedlings, dead
   flowering stems and small tufts.

## References

No new photograph was added. A new search of Wikimedia Commons for close
views of chamise, sage scrub and verge litter in the Santa Monica Mountains
was refused for too many requests, as it was during the first pass. The
three openly licensed photographs listed in
[godot-environment-art.md](godot-environment-art.md#real-references) were
used again, from outside Git. What they show and this pass acts on: scrub
grows as rounded mounds that are dense to the ground with near-black
interiors, and the ground between is littered and broken up, not clean.

The plants themselves are the two plates of the existing chaparral atlas
(`chaparral.webp`, already shipped) and the stones use the existing
`aerial_rocks_02` scan. No asset was added, so the download does not grow.

## Reuse review

| Option | Result |
| --- | --- |
| The existing card plants and their baked positions | Reused as the far form and as the only source of where plants stand. Nothing is placed twice. |
| The existing atlas plates | Reused. Kits are cut from them, so a kit and its far form are the same plant. |
| Godot `MultiMesh` with visibility ranges | Used for kits. One per 32 m cell, culled by the engine. |
| The environment field (`addons/anka_world/environment`) | Reused for ground height and slope under cover, shade on cover and kits, and the lift that stands a kit on the measured ground. |
| `landscape.gd`'s role for each baked mesh | Reused. The cover mask is told ground, structure or object by the same call. |
| Scatter and terrain add-ons (ProtonScatter, Terrain3D's instancer) | Not tried. They place from editor nodes or their own terrain, per place. The sections here are streamed runtime glTF and a second location must need data alone. |
| Scanned plant models from free libraries | Not tried in this pass. They would add download size and a second kind of plant beside 136,000 cards. Kits from the shipped atlas cost nothing to download. Worth a pass of its own for a few hero species. |

## What changed

Reusable code is in `godot/malibu/addons/anka_world/vegetation/` and knows
no species, atlas or place. Its own description is the README in that
folder. Malibu's data and adapter are `godot/malibu/flora.gd`.

**Kits.** Inside 64 m of the eye a shrub or grass is drawn as a kit: 23
cards for a shrub, 13 for a grass patch, cut from the plant's own plate and
set inside a dome. The whole plate still stands on three cards through the
axis, so the plant keeps its outline where it changes form. Round those
stand seven smaller copies that lean out, four pieces of crown are laid over
the top for an eye above, and five low sprays make a skirt. Every card draws
the plate at its own scale or smaller. Three shrub variants and two grass
variants are shared by all plants. A plant keeps its variant, its tint and
its turn.

Leaves near the core of a kit get 0.6 of the sky and 0.68 of the sun the
rim gets, measured across the dome at each fragment. The shadow map does the
rest: 23 cards shade each other and the ground. No painted gradient is used.

**Crossfade.** The baked card shader in `scenery.gd` discards the fragments
of a shrub or grass card inside the ring, and the kit discards its own
outside it. Across a 10 m band the two tests are complementary, pixel by
pixel. Trees and palms are untouched.

**Ground cover.** Six layers are drawn on a grid that travels with the eye:

| Layer | Mesh | Reach | Where |
| --- | --- | --- | --- |
| Pebbles | generated stone, rock scan | 7 m | everywhere, more on worn ground |
| Stones | generated stone, rock scan, casts shadows | 30 m | more on steep ground |
| Leaf litter | generated leaves and twigs | 12 m | only in shade |
| Tufts | six grass-plate cards | 42 m | off worn ground, in sun |
| Seedlings | six shrub-plate cards | 60 m | off worn ground |
| Dry stalks | four flowering stems of the grass plate | 36 m | in sun |

Nothing is stored per place. The vertex shader hashes the whole-number world
cell under each slot, so a cell holds the same thing every time the eye
returns.

**Contact.** A top-down mask, 160 m across at 0.16 m a texel, records
plantable terrain and everything lying on it. Roads, stripes, sidewalks and
slabs block cover. Buildings and walls block their whole footprint and mark
themselves as structures. Wires, eaves and lamp arms more than 1.2 m up do
not block. Sand and swash are not plantable, and the graded shoulder within
2.5 to 11 m of the road counts as worn. Cover also needs level enough
ground, so a kerb or a cut bank holds nothing.

Kits read the same mask. Each vertex is walked out from the plant's stem and
stops short of the first structure on its way, and the low parts of a kit
fold back off paving. The baked cards never did either.

**Integration.** `scenery.gd` creates `flora` after `landscape` when
`flora.gd` is in the project and `--no-flora` is not given. It runs inside
the calls the app and the labs already make:

| Call | What flora does there |
| --- | --- |
| `scenery.prepare_meshes` | reads plants off each card mesh while its arrays are at hand |
| `scenery.survey` | registers each mesh with the mask |
| `scenery.environment_sync(camera, rig)` | `flora.sync(camera)`: builds pending cells, moves the rings, redraws the mask when due |
| `scenery.environment_settling()` | also true while cells are unbuilt or the mask is behind |
| `scenery.breeze` | wind for kits and cover |

`scenery.flora.counts()` returns `plants`, `plant_cells`, `plant_draws`,
`plant_ms`, `cover_layers`, `cover_slots`, `mask_surfaces` and
`mask_captures`. `environment_views.gd` writes them to its report.

Switches, all user arguments: `--economy` (smaller profile), `--no-flora`,
`--no-kits`, `--no-cover`. A build without `flora.gd` behaves as before.

**Profiles.**

| | Normal | Economy |
| --- | --- | --- |
| Kit ring | 64 m, 10 m band | 30 m, 8 m band |
| Mask | 160 m at 1024 texels | 80 m at 512 texels |
| Cover reach | as the table above | half, no stone shadows |
| Cover slots | 14,078 | 3,502 |

## Measured, inferred, invented

- Measured: where each plant stands, its height, width, turn and tint. They
  are read from the baked cards. Ground height and slope under cover, from
  the environment field. What blocks cover, from the baked meshes.
- Inferred: which cards are one plant (cards that share a root within 0.4 of
  their radius). The worn shoulder, from distance to the road in the
  terrain's UV. Sand, from the same and height.
- Invented: every kit recipe, every cover layer's density, size, habitat and
  tone, the core light shares and the generated stones and litter. They were
  set by eye against the plates and the references. None is surveyed.

## Evidence

Machine: Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal, 1280 by 720.

| Check | Result |
| --- | --- |
| `godot/tests/anka_vegetation.gd` (headless, addon) | passed |
| `godot/tests/anka_vegetation_views.gd` (Metal, addon, two synthetic places) | passed |
| `godot/tests/flora.gd` (headless, adapter; cards at the origin and moved, sloped and reordered) | passed |
| `godot/tests/landscape.gd`, `godot/tests/anka_environment.gd` against the candidate | passed |
| `godot/tests/environment_views.gd` (Metal, Malibu, 14 views and 3 passes) | completed before and after, normal and economy, and with each switch |
| `--no-flora` against the unmodified build, five views | no pixel differs |
| One view reached by two routes in two runs (hillside, yard) | no pixel differs |
| `godot/tests/world_study.sh` with `OFFSCREEN=1` on the candidate (the full app), cinematic and balanced | passed: 18 samples each, no errors, 18 nonblank views matched their recorded pixels |

The addon's lab places a slab, a 0.5 m wall and a wire on level ground at
the origin and on a 20 degree slope 5 km away, with a stone in every cell
and a plant 0.45 m from the wall. From above, in both places:

| | Plain | Terrace |
| --- | --- | --- |
| Pixels cover changed on open ground | 31% | 29% |
| Under the wire | 31% | 29% |
| On the slab, on the wall | 0, 0 | 0, 0 |
| Pixels the kit changed beyond the wall | 0 | 0 |
| The same with `give_way` off (control) | 10% | 5% |

Malibu, two settings. The first is the verge, agave bed and hillside between
stations 15150 and 15530 that the first pass used. The second is 1 to 2 km
on: a hillside verge with a sidewalk at 16400, a house yard at 16800 and a
garden wall at 17600. Share of pixels that changed by more than 12 levels of
255 between before and after: verge 37%, agave bed 22%, hillside 21%, verge
from above 46%, yard 14%, garden wall 8%, driver's view 3%.

Mean frame luminance fell by 1 to 9 levels of 255 (verge 116 to 108, agave
bed 120 to 115, hillside 114 to 110, yard 126 to 124, driver's view 138 to
137). The change is shape and shade inside plants, not a darker picture.

Counts in the after build: 136,421 plants registered as kits in 1,378 cells
and 5,700 MultiMeshes for the whole corridor, read from the cards in 0.37 s
during load. 1,809 meshes in the mask. On the verge view, draw calls went
from 1,748 to 1,794, primitives from 1.45 to 1.82 million and shadow draws
from 174 to 321.

### Cost

Milliseconds per unpresented frame, 90 frames at a fixed view and 132 along
a pass, all in one session:

| View | Before | After | Cover alone | Kits alone | Before, economy | After, economy |
| --- | --- | --- | --- | --- | --- | --- |
| Verge | 13.3 | 16.3 | 14.2 | 15.1 | 11.4 | 13.0 |
| Agave bed | 14.6 | 17.4 | 15.2 | 16.4 | 12.4 | 14.2 |
| Hillside | 10.8 | 13.3 | 11.2 | 12.1 | 8.4 | 9.5 |
| Driver's view | 13.3 | 15.5 | | | 11.2 | 12.4 |
| Yard, second setting | 11.4 | 14.5 | 12.3 | 13.1 | 9.3 | 10.7 |
| Walking 25 m | 12.0 | 14.3 | | | 9.8 | 11.4 |
| Driving 300 m | 13.7 | 17.3 | | | 11.1 | 14.9 |

The pass costs 2.2 to 3.1 ms a frame standing or walking and 1.1 to 1.8 ms
in economy. Kits are about three quarters of it. With `--no-flora` the cost
is nil and the picture is the old one.

The initial 300 m test moved 2.3 m per frame and added 3.6 ms in standard
mode and 3.8 ms in economy. Its component trials implicate plant geometry.
The integrated rerun used 601 positions over the same 300 m (0.5 m per
step). With --no-flora it took 12.38 ms per forced frame and with the
new vegetation 14.71 ms. The observed increase of 2.33 ms rules out
simply scaling the extra cost by the distance ratio for this run. These
are two individual runs on the same machine, not presented driving FPS.
Use road-speed.json as poses.json with the --pace command below. See the
[control](../records/runs/engines/vegetation/road-control.json) and
[enabled](../records/runs/engines/vegetation/road-enabled.json) logs.

## Reproducing

```sh
V=$HOME/Wanderlust-native/M3-vegetation     # disposable, outside Git
SRC=$HOME/Wanderlust-native/Living-1480c48-checked/MalibuOne
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p $V/home $V/before $V/after $V/lab
cp -cR $SRC $V/base && cp -cR $SRC $V/cand

# Stage the branch into the candidate.
cp godot/malibu/{scenery.gd,flora.gd,landscape.gd,main.gd} $V/cand/
rm -rf $V/cand/addons && cp -R godot/malibu/addons $V/cand/addons

cp records/runs/engines/vegetation/poses.json $V/before/ && cp $V/before/poses.json $V/after/
for pair in "base before" "cand after"; do set -- $pair   # bash; zsh needs ${=pair}
  HOME=$V/home $GODOT --path $V/$1 --audio-driver Dummy \
    --script $PWD/godot/tests/environment_views.gd -- --capture-trial $V/$2 --pace \
    -NSAppSleepDisabled YES
done

# The addon and the adapter by themselves.
for t in anka_vegetation flora; do
  HOME=$V/home $GODOT --headless --path $V/cand --script $PWD/godot/tests/$t.gd
done
HOME=$V/home $GODOT --path $V/cand --audio-driver Dummy \
  --script $PWD/godot/tests/anka_vegetation_views.gd -- $V/lab -NSAppSleepDisabled YES
```

Add `--economy`, `--no-flora`, `--no-kits`, `--no-cover`, `--only id,id` or
`--mask` (saves the cover mask beside each view) after `--capture-trial DIR`.
Run one renderer at a time.

## Limits

- The agave rosettes are the same meshes as before. Their bed gained cover,
  shade and neighbours, not new leaves.
- Kits are darker in their cores than the cards beyond the ring, so on a
  hillside the ring can be read as a change of tone at 64 m. The far cards
  would need the same core shading to match, which they cannot compute.
- The extra cost of driving (above) is unexplained. Next step: time the
  stand alone along the pass at 0.5 m a frame, then with kit shadows off and
  with one cell size, to see which the cost follows.
- Frame rates were not measured. No frame was presented.
- Cover reaches only as far as the field's near level, 192 m across and
  centred ahead of the eye, so behind a walker it stops about 35 m back (15 m
  in economy).
- Vehicles and people are not in the mask. A parked car stands on paving,
  which holds no cover, but a car driven onto the verge passes through tufts
  and nothing bends.
- A plant baked with its stem on paving or inside a footprint is left as it
  was. A wall less than two mask texels wide (0.3 m) can be stepped over by a
  large shrub.
- Tones, densities and recipes are invented. No species list or cover survey
  backs them.
- The browser build is unchanged. This pass is native only.

## For the coordinator

- The pinned engine tree gains `addons/anka_world/vegetation/`, so
  `godot/anka-world.lock.json` and the upstream need the folder. Nothing in
  `addons/anka_world/environment/` or `lighting/` changed.
- `flora.gd` must be copied into the generated project beside
  `landscape.gd`. Without it the build runs as before.
- Tests to register: `anka_vegetation` and `flora` (headless),
  `anka_vegetation_views` (renderer, one argument: an existing directory).
- `godot/tests/environment_views.gd` gained `--no-flora`, `--no-kits`,
  `--no-cover` and `--mask`, and reports `flora` counts. It still runs
  against a build without `flora.gd`.

## Remaining directions

1. Hero plants: a few scanned or modelled species (agave, laurel sumac,
   giant wild rye) through the same stand, with a far form each.
2. Far cards that match a kit's core shade, or a longer ring on fast Macs.
3. Cover that parts round feet and tyres, from the positions the game
   already has.
4. Wet and burnt states for cover, driven by the weather the rig already
   publishes.

## Integrated export

Anka World 18249de is pinned in Wanderlust. The Mac build staged the
complete native template and rebuilt the game data with the same cached
M3 meshes. In the [packaged views](../records/runs/engines/vegetation/packaged.json)
the adapter registered 136,421 plants across 1,378 cells, six cover layers
with 14,078 candidate slots and 1,809 mask surfaces. These are registration
counts, not visible plants or draw calls per frame. Use verify_views.py
with --require-landscape --require-flora on the Forward+ package. The
native runner includes both headless checks. Pass --metal to additionally
run the isolated two-setting GPU lab after the headless checks.

The combined suite passed 50 headless entries plus the isolated Metal
vegetation lab. The six-location study passed 18 PNG samples per tier in
cinematic and balanced mode. The camera records matched the previous
cinematic build. The standard 15-view gate requires both --require-landscape
and --require-flora. The previous package failed the latter as expected.
See [verification](../records/runs/engines/vegetation/verification.log).

## Review correction · 0abf186

The initial field used horizontal distance in the shaders but 3D distance
for engine visibility. This could hide a whole uphill group before the
old card reappeared. The updated engine measures both forms in 3D and
computes a conservative radius from half the actual cell diagonal after
each update. The tests check all eight corners. A separate stress fixture
added 80 m of elevation to a previously populated cell. It passed in both
profiles. This does not fix the difference in core colour between detailed
and distant plants. Far cards still evaluate distance by fragment.

Run `godot/tests/mac_environment.sh "$BUILD" "$OUTPUT"` on a Mac with
an absolute build directory containing the signed app and its generated
project. Use a fresh output path. This verifies the signature, rejects
shader errors and checks 15 captures with and without vegetation. It
requires registered populations and an increase in both geometry and
visible pixel differences at two fixed poses. See reviewed-package.json,
reviewed-control.json and verification.log alongside the first pass.

The 601-position benchmark above belongs to 18249de. It cannot establish
a live driving frame rate or predict cost after the range correction.

The post-review Metal repeat (same 601 positions) took 12.25 ms with --no-flora and 14.60 ms with plants. The hillside took 10.37 and 13.15 ms respectively. Both six-view study tiers passed again, along with the 50 headless checks and the separate GPU lab.
