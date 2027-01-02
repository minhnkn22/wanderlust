# place

One-call host (`mounted.gd`) and parcelled street-corridor streamer (`corridor.gd`) that stand a mounted place package (`res://places/<id>/`, pinned by `tools/play/place.py`) from its own data, without any place names, coordinates or tuning in the engine.

## Usage

```gdscript
const Mounted := preload("res://addons/anka_world/place/mounted.gd")

var world := Mounted.new()
add_child(world)
world.stand("my_place", {"camera": camera, "rig": rig})   # or omit rig to let Mounted build it
world.step(dt, eye)
```

In `starter/place` and `starter/story`, add `"place": "<id>"` to `game/data/place.json` and the starter stands it automatically (games without `"place"` keep their previous path at zero extra cost).

## What stands automatically when data is present

| Part name | Package data | Shared module |
| --- | --- | --- |
| `rig` | `data/place.json`, `data/look.json` | `lighting/light_rig.gd`, `lighting/clock.gd` |
| `town`, `finish`, `plants` | `built/town` or `layout.town`, `built/finish`, `data/finish.json`, `built/{beside,lawns,sward}.bin` | `streets/town.gd`, `finish/finish.gd`, `planting/` |
| `ground` | `data/place.json` (`floors`, `blocks`), `built/ground/crossings.json`, `buildings.json` parking floors | `walking/ground.gd`, `paving/paving.gd` |
| `water`, `shore`, `mirror`, `skyline` | `data/surfaces.json` (`water`, `rows.sand`), `built/ground/shores.glb.bin`, `built/scans`, `assets/sand/beach` | `lagoon/lagoon.gd`, `shore/sand_relief.gd`, `shore/beach.gdshader`, `environment/mirror.gd`, `environment/skyline.gd` |
| `canyon`, `lawn`, `pits` | `built/ground/lawn.bin`, `built/ground/plants.json`, `built/finish/{lies,land}.bin` | `environment/canyon.gd`, `planting/lawn.gd`, `planting/tufts.gd`, `roadside/pits.gd` |
| `furniture`, `lamps`, `signs`, `fences`, `shopfronts` | `built/ground/set.json`, `data/furniture.json`, `data/lamps.json`, `built/ground/signs.bin`, `built/finish/grounds.json`, `data/shopfronts.json` | `streets/furniture.gd`, `roadside/lamps.gd`, `streets/fences.gd`, `finish/shopfronts.gd` |
| `landmarks`, `porches` | `data/landmarks.json`, `data/porches.json`, `built/finish/points.json` | `architecture/landmarks.gd`, `lighting/porch.gd` |
| `far_country` | `data/place.json` (`far_country`) or `data/surfaces.json` (`villages`) + `built/ground/land.bin` | `landscape/far_country.gd` |
| `corridor`, `coast` | `data/place.json` (`corridor`: `streets`, `street_prefix`, `houses_prefix`, `homes_prefix`, `bluff`, `plants`, `turf`, `coast`) | `place/corridor.gd` (`streets/sheet.gd`, `kerbside/street.gd`, `fronts/fronts.gd`, `architecture/homes.gd`, `streets/bank.gd`, `water/sea.gd`) |
| `road` | `data/road.json`, `data/stretches/`, `data/place.json` (`look`, `sea`, `start.stretch`) | `onward/road.gd`, `environment/scanned.gd` |

## Options

| Key | Type | Effect |
| --- | --- | --- |
| `parts` | `Dictionary` | Switch a part off (`false`), pass settings (`Dictionary`), or replace it (`Node` or `Callable(mounted) -> Node`) |
| `facts` / `overlay` | `Dictionary` / `String` | RFC 7396 merge patch layered over `data/place.json` |
| `overlays` | `Dictionary` | Per-file overrides (`finish`, `surfaces`, `furniture`, `landmarks`, `porches`, `look`, `shopfronts`, `views`, `stops`, `bays`) |
| `rig` | `LightRig` / `false` | Bind an existing rig instead of creating one |
| `camera` | `Camera3D` | Camera used for front culling, planar mirrors, far clipping and night exposure |
| `wet` | `Wet` | Shared weather/wetness state |
| `quality` | `String` | `"full"`, `"middle"`, `"cheap"`, or `"auto"` (reads `--cheap`/`--middle`) |
| `assets` | `String` | Shared engine assets root (default `"res://assets"`) |
| `invented_signs` | `bool` | Keep the finish pack's default invented shop signs instead of the package's `over.walls.signs` |
| `show` | `String` | Force a seasonal/holiday palette show, or `"none"` to disable date matching |
| `offset` | `Vector3` | World offset so two mounted places can stand side by side |

## What it hands out

- `town`, `finish`, `corridor`, `road`, `rig`, `clock`, `wet`, `lakes`, `furniture`, `landmarks`, `far_country`
- `ground()` — `Footing` or `Ground` for walkers and vehicles
- `hulls()` — obstacle `blocks`, `floors`, `walls`, `landmarks` and `outlines`
- `places()` / `place_at(name)` / `views()` / `start_pose()`
- `part(name)` / `active_parts()`
- `progress()` / `stage()` / `ready_to_show()`
- `teardown()` — releases all threads and nodes cleanly without leaks

## Cost & limits

- Stands only parts whose data exists in the package; absent parts add zero nodes, draws or memory.
- Layer: **Systems** (`tests/circles.py`). Never imports `story/` or any place-specific names.
- Story-specific venues, interiors, NPC casts, vehicles/traffic counts and mission-specific props stay in the game (mounted beside `Mounted` or via `parts` replacement).
