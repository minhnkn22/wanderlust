# The Golden Gate Hotel, 775 Bush Street

Where the trip ends: a narrow house of four storeys on the south side of Bush Street between Mason and Powell, with
its front, its lobby, a stair and one guest room over the door. Everything is rebuilt from `plan.json` by `make.py`.

| What | Where |
| --- | --- |
| Every number of the house, each marked M (measured), I (inferred from photographs) or V (invented) | `plan.json` |
| The block it stands in | `game/data/story/sf_bush/`, from [../../streets/sf_bush](../../streets/sf_bush/README.md) |
| Lobby, hall and stair; landing, guest room and the well over the stair | `game/data/story/sf_golden_gate/lobby.*`, `upper.*` (+ `_light/` when baked) |
| The front as triangles | `game/data/story/sf_golden_gate/front.glb.bin`, `front.json` |
| Where the house stands, anchors, views | `game/data/story/sf_golden_gate/place.json` |
| The scene the story mounts, and the script that draws the place | `game/story/places/sf_golden_gate.tscn`, `sf_golden_gate.gd` |

## For the story

Mount `res://story/places/sf_golden_gate.tscn` at `place.json`'s `mount.at` and turn it by `mount.yaw` about Y, in the
town `res://data/story/sf_bush` (origin 37.79025 N, 122.4098 W; x east, z south, y metres NAVD88). The house's own
metres: x east along Bush Street from the outer face of its west wall, z south into the house from its front, y up
from the lobby's floor, which is the pavement before the door (49.45 m).

- `Floors`, `Solids`, `Anchors` as at Bubuey's. Floors and solids carry `metadata/storey = [low, high]` in the scene's
  metres: the guest room lies over the lobby. `story/shell.gd` hands them to the walker as `low`/`high` when the pinned
  engine has `Ground.STOREYS` (Atum World `feat/bush`), and leaves the upper storey out when it has not, so that the
  street and the lobby work with the engine as pinned today.
- Anchors: `spawn` (pavement before the door), `bay` (at the kerb, a car along it; `bay_yaw` in place.json), `door`,
  `lobby`, `fire`, `desk`, `checkin` (where a guest stands), `staff` (behind the desk), `lift` (a cage that stands
  still), `stairs`, `stairs_top`, `room_door`, `room`, `bed`, `bedside`, `window`.
- `level(eye)` says how much of the day reaches an eye; `lit(on)` switches the lamps; `at(p)` turns the house's metres
  into the world's.
- The scene also draws what is round the house, one picture after the house itself and one after the other (`around`
  turns true, `timing` says how long each took): the fronts of 43 neighbours along Bush Street, and the street's
  trees, tree pits, lamps and parked cars. They are written in the town's metres and hang under a node `Town` that
  undoes the mount, so the scene must be mounted at `mount.at` and `mount.yaw` for them to fit the town's boxes.
  `daylight(day)` hands the trees the light on level ground, as at Bubuey's.
- The street is one way to the east and falls to the east: a car arrives from Mason Street, downhill, with the hotel on
  its right.

## Measured, inferred, invented

- **M** Where the house stands, its width (7.05 m) and depth (25 m), the height of the pavement, the bays' width and
  projection: the city's outline (DataSF ynuv-fyni, building 34806, PDDL) and the laser (USGS 3DEP, public domain).
- **I** From the hotel's own pictures, looked at once and not kept: four storeys, cream stucco, the door on the east side
  under a small gabled porch, a window of three lights beside it, a dark cornice with a railing, two bays of three sides
  with dark pointed roofs, a white iron fire escape between them, a stepped gable; in the lobby a fire with a marble
  surround and a dark mantel; in a room yellow walls, a pale bedcover, wicker chairs in the bay, patterned curtains.
- **V** Every window's size, the storeys' heights beyond their count, the whole plan inside (where desk, hall, stair and
  lift are was not found), the furniture's sizes, the sign. The sign says "Golden Gate Hotel", as the old game did, in
  lettering of our own: no logo. No guest, no member of staff and no resident is named or shown.

## Costs

First step, 28 December 2026, `views/forward.jpg` and `views/forward.json`: 13 views at 8:06, 13:00, 18:30 and 21:00 in
Forward+ on the desk machine (not yet in Chrome, where the light is to be judged and the memory counted).

| What | Measured | Budget |
|---|---|---|
| Download: town 7.2 MB, hotel 6.9 MB, plants 2.1 MB | 16.2 MB | 20 MB |
| Scene built / first picture | 307 ms / 108 ms | 2 s of blocking |
| Row of fronts / trees, lamps, cars, each spread over later frames | 57 ms / 417 ms | |
| Draws in a view | 253 to 693, median 507; **over 600 in 8 of 52**, all at low sun (18:30 and one at 8:06), worst `uphill` 693 | 600 |
| Triangles in a view | 0.17 to 1.35 million | |
| Graphics memory | 258 MB on the desk; **not measured in the browser** | 250 MB in the browser |
| Median frame | 15.2 ms | |

Open for the second step: the draws at low sun (shadow passes of trees and cars), the memory in Chrome.

## Does not yet look like a photograph

- The neighbours' fronts are drawn by seed from a regional style on the city's true outlines and heights: the right
  kind of house in the right place, not the house that stands there.
- Mason, Powell, Pine and Sutter are plain blocks with unmeasured street widths; no crossing markings were checked.
- Cars further than 32 m are the plain kind and show it when one walks up to them; street lamps hardly light the road.
- Lobby walls at night are blotchy; the room at night is dim; headboard and chest are too pale; wood has no grain.
- The plan inside, the lift (a still cage) and every piece of furniture are invented.

## Checks

`godot --headless --path game --script res://../tests/sf_hotel.gd` mounts the scene through `story/shell.gd` where it
stands and once askew somewhere else, and walks from the threshold to the desk, round it, down the hall, up the 23
treads, into the room, to the bed and into the bay, 10 cm at a time: no wall in the way, no step higher than 0.35 m.
The west wall, the desk, the front wall, the room's walls and the stair's sides must stop a walker, and the same spot
must be the lobby's floor for feet below and the room's for feet above. With the engine as pinned today it walks the
ground storey only and checks that the upper one was not handed over.

## Build

```sh
ATUM=~/Wanderlust-native/work/fable-engine      # Atum World with tools/houses/terrace.py and tools/interior/hotel.py
LIGHT=draft python3 sources/venues/sf_golden_gate/make.py          # LIGHT=web is what ships, LIGHT=none bakes nothing
python3 sources/venues/sf_golden_gate/make.py front place          # single steps: rooms, front, place
```

Look at it: `godot --path game res://story/places/look.tscn -- --place sf_golden_gate --town sf_bush --latitude 37.79 --declination 20 --capture FOLDER`.
