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
| Carpet, cane, marble, curtain cloth and three prints for the walls, all drawn by rule in `art.py`, none taken from anywhere | `game/data/story/sf_golden_gate/pictures/` (283 KB) |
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
- **I** From the same pictures, for the second step: the room is about as wide as deep (4.1 by 4.95 m here, it was a
  corridor of 2.6 m before), an armoire of dark wood on the wall opposite the bed, a chest, a lamp at the bed,
  curtains tied back at the bay; a dark green carpet with a small pale figure; landscapes in gilt frames.
- **V** What the three prints show (a red bridge at dusk, a coast road on a concrete arch, a plan of this block from
  the city's outlines): they are ours. The carpet's and the curtain's figure.
- **V** Every window's size, the storeys' heights beyond their count, the whole plan inside (where desk, hall, stair and
  lift are was not found), the furniture's sizes, the sign. The sign says "Golden Gate Hotel", as the old game did, in
  lettering of our own: no logo. No guest, no member of staff and no resident is named or shown.

## Costs

Second step, 28 December 2026, in Chrome (a page of the viewer by itself, WebGL 2 without threads, 1280 by 720, on the
desk machine): `views/chrome.jpg` is the sheet, 8:06, 13:00, 18:30 and 21:00 from left to right, and
`views/chrome.json` the numbers of all 13 views at those hours. `views/page.sh` makes that page and
`views/chrome.mjs` photographs it; the hotel's views in the story's own page are the lead's to add. `views/forward.*` are the first step's, kept to compare.

| What | Measured | Budget |
|---|---|---|
| Download: town 7.2 MB, hotel 9.0 MB (rooms 4.6, their light 3.9, front 0.4, pictures 0.3), plants 2.1 MB, scans 0.9 MB | 19.9 MB | 20 MB |
| Scene built / first picture (Forward+, desk) | 437 ms / 128 ms | 2 s of blocking |
| Row of fronts / trees, lamps, cars, each spread over later frames | 69 ms / 927 ms | |
| Draws in a view, Chrome | 564 at most (`uphill` and `bed` at 18:30), median 387; **none of 52 over 600** | 600 |
| Graphics memory, Chrome | 166 MB | 250 MB |
| Median frame, Chrome | 16.7 ms | |
| New shaders' pictures | wall 3 (palettes, scan, relief), glass 0, pavement 2 | 11 |

How the draws came down from 751: the town is shown 200 m round the eye (`REACH` in `sf_bush_looks.gd`), everything of
one plain colour on a front is one surface (24 surfaces were 6, and each is drawn again in every shadow map), the room
upstairs is not drawn for an eye in the street nor the lobby for one upstairs, one whole car stands beside a walker and
none for an eye indoors, trees beyond 45 m throw no shade. Two thirds of what is left are the town's streets.

## Against photographs

Held beside the hotel's own pictures and street photographs of Lower Nob Hill, looked at and not kept.

- **`street` (the front from across the road).** Right: a narrow cream house of four storeys between a low white shop
  with an awning and a low black front, a taller brick house with fire escapes beyond; two bays with pointed roofs, the
  white iron escape between them, a dark porch with the name. Differs: the real stucco is scored into blocks on the
  ground storey and has mouldings round every window that are only bands here; the neighbours have the right kind and
  colour but not their real windows; the sky is clean where the city has haze.
- **`bay` (from the kerb at the door).** Right: plaster with relief, a lobby seen through the window with its lamps and
  desk, squares scored in the pavement, a lid in it, brass by the door. Differs: glass mirrors two colours and not the
  houses opposite; no dirt in the corners of sills, no cables, no bell panel, no numbers on the transom; the rain marks
  are faint in the afternoon sun.
- **`uphill`, `downhill` (along Bush Street).** Right: the street's fall, parked cars on both kerbs, meters, a mended
  strip, lit windows of many kinds after dark, trees in their pits. Differs: the overhead trolley wires that the map has on 11 ways of this
  block are not drawn, no traffic lights or street signs at the crossings, Mason, Powell, Pine and Sutter
  are still plain boxes, road markings are the tool's and were not checked, lamps light the road little.
- **`lobby`, `fire`, `desk`.** Right: fire with a marble surround and dark mantel, wicker chairs, pictures in gilt frames,
  patterned green carpet, a key rack. Differs: the real lobby is fuller (plants, a clock, books, more lamps), its walls
  have panelling below a rail; ours are one paint. A trace of mottling stays on the ceiling after dark.
- **`room`, `bed`, `window`.** Right: proportions, yellow walls, pale cover, dark armoire and chest, a lamp at the bed,
  curtains tied back, the street through three windows of the bay. Differs: the bed has no pillows and its headboard
  is a pale board, the curtains are plain sheers where the real ones are patterned drapes, no radiator, no washbasin,
  no skirting detail; the pendant globe is ours.

## Does not yet look like a photograph

- The neighbours' fronts are drawn by seed from a regional style on the city's true outlines and heights; four beside
  the hotel also have their real kind and colour. None has its real windows.
- Mason, Powell, Pine and Sutter are plain blocks with unmeasured street widths; no crossing markings were checked.
- Cars further than 40 m are the plain kind; two of the game's six models are left out for their makers' emblems.
- The plan inside, the lift (a still cage) and every piece of furniture are invented.
- Baked light of the rooms is noisy with few rays; `RAYS=512` is what ships (8 minutes for both rooms).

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
LIGHT=draft python3 sources/venues/sf_golden_gate/make.py          # RAYS=512 LIGHT=web is what ships, LIGHT=none bakes nothing
python3 sources/venues/sf_golden_gate/art.py game/data/story/sf_golden_gate/pictures sources/streets/sf_bush   # carpet, cane, marble, cloth, prints
python3 sources/venues/sf_golden_gate/make.py front place          # single steps: rooms, front, place
```

Look at it: `godot --path game res://story/places/look.tscn -- --place sf_golden_gate --town sf_bush --latitude 37.79 --declination 20 --capture FOLDER`.

In a browser the viewer takes the same words from the page's address (`?place=sf_golden_gate&town=sf_bush&latitude=37.79&declination=20`)
and shows a view when the page asks: `atumLook.show("street", 18.5)`, then `atumLook.done` holds draws and graphics memory.
