# Atum World integration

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

## Still only here · 23 December 2026

The owner plans a second place, Hanoi. A place should be data and assets, so
these move into Atum World before anyone builds on them. Order is by what the
second place needs first.

| What | Where it is now | What stops it moving as it is |
| --- | --- | --- |
| Map data to roads, terrain and buildings | `bake.js`, `export.mjs`, `beach.mjs`, `architecture.mjs`, `route.mjs`, `pacific.mjs`, `src/` | Runs the browser game to make its meshes. One coast road, no street grid |
| Loading the place in sections, materials | `scenery.gd` | Knows Malibu's tile names and finishes |
| Jumping, climbing, steps on slopes | `motor.gd`, `traversal.gd`, `stride.gd`, `plant_feet.gd`, `openings.gd` | Atum World now has `walking/`, brought by Mirasa's homes, with this game's own `stride.gd` inside it. Drop the copy here first, then add slopes, jumps and climbing to that module |
| Traffic, parking, asking what is solid | `flow.gd`, `parking.gd`, `road.gd` | One road described by a single distance along it |
| Test runner, build, Mac package, picture checks | `check.mjs`, `build.mjs`, `tests/verify_views.py` | Lists of Malibu's tests and views |
| People: baking bodies, clips, poses, boarding | `people.mjs`, `boarding.mjs`, `people.gd`, `boarding.gd` | Seats, counters and steps are written in the code |
| Rescue, self-driving help | `recovery.gd` | Same single road |
| Mirrors, wiper timing, screen, cabin adapter | `mirrors.gd`, `wipers.gd`, `dashboard.gd`, `vehicle_lights.gd` | Small. Needs a second car |
| Rain, wet road, puddles | `pacific.gd`, `pavement.gdshader`, `windshield.gdshader` | Mixed with the coast's adapter |
| Music, saves, phone-like panels | `music.gd`, `game.gd`, `hud.gd` | Mixed with the trip |
| The Model Y, cleared scans, recordings | `godot/vehicles`, `src/assets`, `godot/sound` | Need a shared asset pack with their credits |

What a place like Hanoi needs that Malibu never did: a street grid, motorbikes
in swarms and their riders, narrow houses in rows, crowded pavements, overhead
wires, haze. Those start in Atum World.

Already there from Mirasa's homes, so not to be built again: doors, drawers,
curtains and things to pick up (`handling/`), baked daylight for rooms
(`roomlight/`), closed solids and tap-to-walk (`walking/`). Measuring is on its way.

A tiny street from another country, built from data alone, is the proof.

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
