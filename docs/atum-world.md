# Atum World integration

## Seventh and eighth rounds: web save protection, unrolled fronts and turf · 2 January 2027

The story [pins](../places/bixby/atum.lock.json) Atum World `b35a4242` ([#157](https://github.com/anka-ventures-labs/atum-world/pull/157) and [#158](https://github.com/anka-ventures-labs/atum-world/pull/158)). California gains synchronous `localStorage` save mirroring and serialized `GodotFS.sync()` (`window.atumSyncFS`), unrolled near building fronts (`fronts/front.gdshaderinc`), faster scanned turf, sliced `skyline.gd`, explicit `textureGrad` gradients, and `light_rig`/`paving`/`finish` hardening with zero local script changes. Re-recorded `tools/story_programs.json.xz` for the updated shaders and reported a pre-existing `lawn.gdshaderinc` missing-uniform defect (`reads`/`heights`/`level`) upstream. See [the eighth-round record](../records/runs/california-eighth-round/README.md).

## Sixth round: sound, parking, cruise, corridors and saves · 2 January 2027

The story [pins](../places/bixby/atum.lock.json) Atum World `2dd1484d` ([#155](https://github.com/anka-ventures-labs/atum-world/pull/155) and [#156](https://github.com/anka-ventures-labs/atum-world/pull/156), landed on `main` at `9ee30b25`). California moved cruise control (`streets/driver.gd`), parking approach and progressive bay pull-in (`streets/parking.gd`), charger lookahead (`streets/wayside.gd`), legacy save import (`Keep.import_legacy()`), room and venue acoustics (`audio/acoustics.gd`, `audio/place_sound.gd`) and boundary crossings (`onward/corridor.gd`) onto the shared engine, fixing seven regressions upstream with unit tests in Atum World.

What stays local: the Dewey Street and hotel shells (`story/shell.gd`, matched by eye), single-scene streaming lookahead (`story/through.gd` `ahead()`, for phone browser memory limits), v1-to-v2 story save steps, and moving-origin road cues. See [the sixth-round record](../records/runs/california-sixth-round/README.md).

## Distance, wear and towns · 1 January 2027

The story [pins](../places/bixby/atum.lock.json) [Atum World #143](https://github.com/anka-ventures-labs/atum-world/pull/143). It adds land drawn coarser in the distance, wear on asphalt by rule for profile roads and network roads, and styles of houses with several tones, tenants and gardens. The engine tests run on an invented shore, invented winding roads and a hillside town. Here they serve two kinds of road, the 206 converted sections and the 18 detailed stretches.

What stays here: the distances at which land gets coarser, chosen for a lens at 1280 by 720, how worn Highway 1 is, and which styles stand in which town. The wear was written after the rules of our Hanoi district, which has wheel tracks, oil, cracks and worn paint. That district still has its own copy for its own road meshes. If it is ever rebuilt, it can take the shared one.

## A break after charging · 1 January 2027

The [Pismo stop](../records/runs/california-golden-hour/README.md) uses the existing Atum World parking, charge-completed event, in-car sleep and rejoin behaviour. The overnight rules, charge curve and movement clock stay in the shared simulation. The choice of a break at one location and the eight-second opportunity to pass belong to the California itinerary. The same optional field on a Point Sur fixture uses a different duration. If a second game needs an optional activity after a service, extract the decision and cancellation handling alongside the shared parking controller.

## Bridge approaches and driving after dark · 31 December 2026

The story [pins](../places/bixby/atum.lock.json) [`82b82058`](https://github.com/anka-ventures-labs/atum-world/commit/82b820589e7e5ceb8e5970262a2348ba74c47e0c). [Atum World #140](https://github.com/anka-ventures-labs/atum-world/pull/140) adds optional approach bends to the suspension bridge builder. It keeps the original straight bridge reproducible and tests the bend on both sides of a span. The California [Marin sheet](../places/bixby/sources/stretches/sf_gate/README.md#marin-approach--31-december-2026) owns the local measurements, support positions and inferred concrete shapes.

[Atum World #141](https://github.com/anka-ventures-labs/atum-world/pull/141) adds a dipped beam for the Compatibility renderer, shares the lamp colours between close façades and distant windows, and keeps the original driver material available to other traffic when a seat takes its own copy. The [browser comparison](../records/runs/california-evening/README.md) uses a highway cut and a city street. The game still owns the choice of sun angle, time of day, regional weather and arrival. Its low-sun shadow setting depends on the size of California’s bluff shadows. Test a second mountainous route before making it a shared default.

The choice to preserve an unobstructed view while driving between surveys belongs to Wanderlust’s story HUD. Atum World’s curtain still handles loading and transitions. A second game that also distinguishes a continuous drive from a selected jump could share this behaviour by passing the reason for a transition alongside the curtain request. The two browser walks test this itinerary’s entrances and interactions with the shared vehicle and walker.

## Denser surveys at a headland · 31 December 2026

[Atum World #138](https://github.com/anka-ventures-labs/atum-world/pull/138) accepts additional ground measurements in a section's local coordinates. It protects pinned verges and existing survey points and checks for observations assigned to the wrong arm of a folded road. The two test settings are a river beneath a bridge and an outcrop beside a mountain bend. The game's first applications are the exposed cut at Point Mugu, the eastern Malibu shoreline and the approach north of Big Sur.

USGS datum offsets, the planting interpretation and the selection of lane runs belong to California. A second region matching Overpass ways or the same elevation service to a profile would warrant moving the appropriate converter to the foundation. The runtime reader, its format and the game control scheme remain compatible.

Three more steps stay with the California converter for now. `readings.py` replaces broken cells of one height atlas with surveyed ones. `hillside.py` splits a footprint on a steep lot into terraces from the same cross sections that Atum packs, and `withheld.py` fills ground that a public photo service leaves blank from an earlier public flight. Neither changes the runtime or its format. A second survey with hillside lots would justify moving the first into `tools/landscape/profile.py`. A second gap in another region would do the same for the second. See [the survey notes](../places/bixby/sources/through/README.md#houses-on-a-slope).

## California drive contributions · December 2026

The story build pins the shared engine through [places/bixby/engine.py](../places/bixby/engine.py) and [its own lock](../places/bixby/atum.lock.json). Its version is independent of the earlier Malibu example. Atum World's [mirror fix](https://github.com/anka-ventures-labs/atum-world/pull/136) applies to any vehicle with a live rear-view display. [The surveyed drive changes](https://github.com/anka-ventures-labs/atum-world/pull/137) keep the pavement aligned across moving origins, add optional registered ground imagery and restrict an assisted service stop to a route that continues to the destination. The shared tests cover a right-hand straight, a left-hand bend, a local hairpin and a streamed estuary. The game repeats the checks with measured California terrain, including a missing neighbour and manual cancellation.

The original Malibu pier, the lidar and imagery registration, the chosen regional species, the fog observations, service destinations and story stay with the game. They use the shared profile, lighting, planting, fixtures, parking and vehicle systems. A second historic road atlas with overlapping local surveys would justify extracting the coordinate adapter. A second regional lighting plan driven by this same cover format would justify a profile dressing recipe upstream.

[Atum World](https://github.com/anka-ventures-labs/atum-world) owns reusable
native runtime systems and independent measurement tools. Wanderlust owns
Malibu's content, local coordinates, regional lighting decisions, actors,
gameplay, art, saved trips and the Mac packaging adapter. Each consumer
chooses when to upgrade. Public visibility does not make either project's
code or content freely licensed.

The [Atum World playbook](https://github.com/anka-ventures-labs/atum-world/blob/c0286f04853ca6a75b6ea1ab93e09b2777006bf9/PLAYBOOK.md)
describes how every consumer returns improvements to the physical simulation
foundation. The studio GitHub owner remains unchanged. Existing local clones
may keep their directory name. Update their remote before refreshing a pin.

```sh
git -C ../anka-world remote set-url origin https://github.com/anka-ventures-labs/atum-world.git
```

Historical evidence, local checkout paths, test names and shader symbols keep the former name for compatibility. The lockfile is now `godot/atum-world.lock.json`. The Godot resource path
`addons/anka_world` remains stable for existing scenes and shaders.

## Reusing lighting and shading in another game

Start with the [lighting module](../godot/malibu/addons/anka_world/lighting/README.md).
It owns solar geometry, atmospheric scattering, the sky tables, ambient
energy and exposure. Supply a regional profile and the scene clock.
[Malibu's adapter](../godot/malibu/pacific.gd) supplies local atmospheric
parameters, cloud image registration and the shoreline coordinate frame.
A new game can use the rig without that adapter. The clear coast and
hazy northern winter in [the dusk test](../godot/tests/anka_dusk.gd)
exercise the same implementation with different data.

Shading is shared by function. The environment module handles sky visibility
and canopy shade. Architecture handles pane response and light emitted by
rooms. Vegetation and shore own their plant and sand shaders. They consume
the light state, so a new material should not introduce another sun clock.

Vehicle paint, glass, trim and cabin light moved upstream on 23 December.
Wet paving is still here. When moving it, separate the optical response from
scan maps, dimensions and regional weather. Validate the shared part against
two different subjects and a moving camera before removing the local one. Keep subjects and their asset
rights in content packs. Record the tested engine revision in the lockfile
so another game can upgrade on its own schedule.

## Upgrade from a reviewed commit

Run these commands from Wanderlust with Node 24, Git and Godot 4.7.2. The
engine checkout is needed only for an upgrade. Replace REV with a full
engine commit hash.

```sh
node godot/engine.mjs
git -C ../anka-world fetch origin
node godot/engine.mjs update ../anka-world REV
git diff -- godot/atum-world.lock.json godot/malibu/addons/anka_world
node godot/check.mjs "$PROJECT"
```

The update copies the Git tree, never an engine worktree's pending edits.
Tests and builds check every file digest against the lock without network
access. Commit the lock and snapshot together. Reverting both returns to
a prior pin. Make shared changes in the engine first and validate them in
a standalone lab plus a real game. Keep third-party rights and geographic
data in the project that owns them.

## Current boundary

The player vehicle now uses the shared chassis directly. The observer for
the 15 fixed views records camera orientation, exposure diagnostics, frame
dimensions, simulated time and rain into metrics.json. It does no work
during ordinary play. The [previous native frames](../records/runs/engines/anka-world/previous.json)
were measured offline with the engine lab from Glass-aa1226e. Values
describe the rendered display, not physical luminance. Compare matched
subjects at the same time and camera and judge motion and detail by eye.

Three.js is historical evidence only. Preserve the playable edition and its
saves. A fresh world bake still uses JavaScript and browser extraction for
existing meshes, scans, poses and maps. This is a build-time dependency
of the game. The standalone engine has none of those imports. Move a
producer upstream only after testing a concrete replacement and retaining
asset provenance. No visual pass needs to reproduce an old browser pixel.

## What moved, and what is still only here · 23 December 2026

Hanoi is the second place. The owner builds it in its own repository, from Atum
World's starter. Whatever Malibu had that it would otherwise write again is there now,
and the starter runs with all of it on made-up and real maps.

| What | In Atum World | Malibu |
| --- | --- | --- |
| Map data to streets, ground, houses | `tools/streets`, `streets/town.gd` | Keeps its own bake: one coast road from the browser game |
| Traffic, driving, being shoved aside, rescue, self-driving | `streets/` | Keeps `flow.gd` and `recovery.gd`, which know one road by a single distance |
| The Model Y, its recipe, cabin and scans | `assets/cars/model_y`, `recipes/cars/model_y` | Uses them, pinned in `godot/vehicles/model_y` |
| The other cars on the road, and the tool that takes in an open model | `assets/cars`, `streets/fleet.gd`, `tools/vehicles/adopt.py` | Uses them through `fleet.show_rows`. Its own shapes and lamp shader are gone |
| Petrol pump, charging post, and a cable that hangs and lies | `assets/forecourt`, `props/fixture.gd`, `props/cable.gd` | Uses them, pinned in `godot/fixtures`. What stands where and what it costs is in `godot/regions/malibu_forecourt` |
| Boulders, and the tools that find them in a laser survey | `assets/stones/boulders`, `stones/stones.gd`, `tools/measuring`, `tools/scan_model.py` | Uses them, pinned in `godot/fixtures/boulders`. Outlines and measured rows are in `godot/regions/malibu_boulders` |
| Scanned sand that follows the shore, beach plants from photographs, and the tools for both | `assets/sand/beach`, `assets/plants/beach`, `shore/sand_relief.gd`, `vegetation/shelf.gd`, `tools/measuring/relief.py`, `tools/sprigs.py` | Uses them, pinned in `godot/fixtures`. `ground.gdshader` says where people walk and where wind blows, `flora.gd` which plant stands where |
| Car parks measured from a survey, the cars that stand in them, light copies of cars, and a street lamp | `tools/streets/lot.py`, `streets/lot.gd`, `streets/lot_cars.gd`, `vehicles/distant.gd`, `props/street_lamp.gd` | Uses them. `godot/regions/malibu_lot` has the plan and the measured result, `lot.gd` the colours, the bins, the neighbour's wall and what one bumps into |
| Cars parked along a road, found on an aerial photograph, hundreds of them at the cost of the near ones | `tools/measuring/kerbside.py`, `along.py`, `streets/lot_cars.gd`, `vehicles/distant.gd` | Uses them, since its #53. `godot/regions/malibu_highway` has the plan, the markings and the cars. `godot/highway.mjs` widens the browser game's baked road, which nobody else has: a second game with such a bake would be the reason to move it |
| Houses with their real heights and roofs out of a laser survey, and fronts of windows, garages and balconies for thousands of them | `tools/houses`, `tools/fronts`, `fronts/`, `assets/walls/coast` | Uses them. `godot/regions/malibu_fronts` has the outlines, the rules and the style. `godot/fronts.mjs` takes the browser game's houses out of its bake, which nobody else has: a second game with such a bake would be the reason to move it |
| Heights of land and seabed out of a published model | `tools/measuring/ground.py` | Uses it. `godot/regions/malibu_coast` has the grid, the fit to this game's flat road and the result. `godot/coast.mjs` joins them to the browser game's code |
| Mirrors, lamps, wipers, rain on the glass | `vehicles/` | Uses them. Its own copies are gone |
| Photographs | `interface/photo.gd` | Uses it |
| The rhythm of steps | `walking/stride.gd` | Uses it. Its own copy is gone |
| Rain, wet ground, clock | `weather/`, `lighting/clock.gd` | Keeps `pacific.gd`, tied to its coast |
| Saves, keys, radio, car and air sound, screen | `interface/`, `audio/`, `streets/dash.gd` | Keeps its own. The shared saves have another file format, and players have trips |
| Recordings | `assets/sounds/everyday` | Its own bank also has the coast and the café |

Since then every batch had its engine half merged first: car parks and yards, the hill side's houses, shops and their names, surveyed trees, the worn surface of a road, signals and lamps, people who cross, kerbs, and on 27 December
hedges, front walls and the reversing camera (#85). Looked through once more that day, file by file, before the pause.

Still only here, each waiting for a second place that wants it:

| What | Where | What stops it |
| --- | --- | --- |
| Jumping, climbing and feet on slopes, as this game does them | `motor.gd`, `traversal.gd`, `plant_feet.gd` | Nothing to move: `walking/walker.gd`, `vault.gd` and `plant.gd` do it for any place. Malibu keeps its own until its pier and steps are walked with them |
| People getting in and out, sitting, serving | `people.mjs`, `boarding.mjs`, `people.gd`, `boarding.gd` | Do not port these. Atum World's draft #24 has driving, boarding, sitting down, getting up, carrying and drinking, solved while the game runs, for any seat. When it lands, Malibu can move to it. Only here: the walk round the car to the handle, the order of door, foot and hip taken from footage (`people/boarding.json`) and the camera meanwhile (`boarding.gd`) |
| Parking by itself in a bay, turning round in a narrow road, battery and charging | `motor.gd`, `road.gd`, `game.gd` | Bays are written into the one road. The reversing camera is `vehicles/rear_camera.gd` there since #85 |
| Lists of tests and views | `build.mjs`, `check.mjs` | Malibu's own. The tools behind them are in Atum World's `tools/play`: packaging, tests side by side, checking and comparing views |

## First checkpoint

The initial snapshot passed the [native checks](../records/runs/engines/anka-world/verification.log).
The integration uses the same chassis tuning as the prior build, with
no profile or save migration. The original three addon files are identical
in the two initial engine commits. The second commit adds the independent
capture-folder tool. Full visual and package checks follow with M2.

The M1 export used the retained local scene cache and rebuilt the native
project with Node 24 and Godot 4.7.2. The signed macOS package contains
both compiled addon scripts. The checksum and isolated headless launch
passed with all 175 sections. This verifies packaging, not the new sky.

## Candidate pins and landing order

Engine PR #9 landed on 22 December 2026 and the pin is reachable from main. For later candidates, use a published branch for
integration before landing, with the full commit hash and remote branch
name. The offline verification and the fixture test run at the start of
npm test. The importer reads local remote-tracking refs, so fetch first.

```sh
git -C ../anka-world fetch origin --prune
node godot/engine.mjs candidate ../anka-world REV feat/atum-world
node godot/tests/engine.mjs
```

After the engine is merged, fetch again and run
`node godot/engine.mjs landed ../anka-world` before merging the game.
It must succeed for the actual pin. If a squash or rebase replaced the
revision, use the normal update command with the landed SHA, inspect the
diff and repeat verification. The normal updater only accepts commits
reachable from origin/main. Neither a passing digest check nor an open
engine PR proves that a revision has landed.

The review follow-up also added a CLI chart check to the engine smoke
suite. The M1 draft pin was 89c5ef9 after a metadata-only history update. Its only change to the vendored
runtime tree since the packaged M1 trial is the labelled license notice.
