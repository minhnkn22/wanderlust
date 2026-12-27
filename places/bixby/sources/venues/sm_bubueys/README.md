# Bubuey's and its block of Berkeley Street

The café where the story has breakfast on its first morning, in its court off Berkeley Street in Santa Monica, and the
real block round it. Everything here is rebuilt from `plan.json` and the map by the scripts beside it.

| What | Where |
| --- | --- |
| The numbers of the place, each marked M (measured), I (inferred) or V (invented) | `plan.json` |
| The block as town data, 22 streets and 25 buildings, 272 KB | `game/data/story/sm_berkeley/`, from `map/` |
| The café's rooms and the furniture of court and yard | `game/data/story/sm_bubueys/room.*`, `yard.*` |
| Where things are for the story, the views, the menu on the board, the drawings on the hall | `game/data/story/sm_bubueys/place.json`, `menu.json`, `mural.png` |
| Palm, small tree, bush and climber, 1.5 MB | `game/assets/story/sm_bubueys/plants/`, from `plants.json` |
| Six scanned surfaces, made small | `game/assets/story/sm_bubueys/scans/`, pins in `scans/polyhaven.json` |
| The scene the story mounts, and the script that draws the place | `game/story/places/sm_bubueys.tscn`, `sm_bubueys.gd` |
| A viewer that photographs it | `game/story/places/look.tscn` |

## For the story

Open the town `res://data/story/sm_berkeley` and mount `res://story/places/sm_bubueys.tscn` **at the town's origin**
(`at: [0, 0, 0]`): the scene is written in the town's metres, x east and z south of 34.03144 N, 118.46281 W. It has what
`story/shell.gd` reads.

- `Floors/ground`: the place is level, so one floor of 150 m lies over all of it at 0.02 m.
- `Solids`: 128 boxes, turned as the court is (44 degrees off the map's grid): walls, counter, tables, benches, chairs,
  pots, fences, the hall, the rest of the shed, the lean-to, the palm, the hedge. The doorway stands open, as it does
  there: no solid has `door`.
- `Anchors`, all Marker3D, turned as the court is (their X runs into the court):

| Anchor | What it is |
| --- | --- |
| `spawn` | on the street before the yard, where one arrives on foot |
| `bay` | the middle parking bay before the picket fence, a car stands nose to the café (`bay_yaw` in place.json) |
| `yard` | under the canopies, before the door |
| `door` | the doorway, 1 m up |
| `counter`, `order` | on the counter's top where one orders, and where the guest stands for it |
| `staff` | behind the counter, on the floor |
| `pickup` | the counter's end by the pastry case |
| `mouth` | where the court opens on the street |
| `court` | the middle of the seating in the court |
| `seat`, `seat_1` to `seat_39` | seats on the benches of the picnic tables and on the chairs, at seat height. `seat` is the first bench of the court |
| `table_1` to `table_5` | tops of the court's tables, to put a plate on |

The string lights and the lamps come on when the sun is low. `lit(true)`, `lit(false)` and `lit_by_sun()` hold or free
them. `daylight(rig.sky_light() + rig.sun_light() * 0.3)` gives the leaves the day's light exactly, otherwise the place reads it
off the sun. Six people of `res://assets/people/lookout` stand about, if that folder is there. **The sun must throw shadows** (`rig.sun.shadow_enabled = true`): the shade of the hall is what the court looks like
in the morning.

## What is measured, what is inferred, what is invented

**Measured.**

- Streets and outlines of the block: OpenStreetMap, taken on 27 December 2026 (`map/map.json` has query and checksum).
  Berkeley Street is the lane the court opens on, not the wide road north-west of it, which is Nebraska Avenue.
- Where walls really stand and how high: USGS laser survey of Los Angeles County, 2023 (`CA_LosAngeles_1_B23`), read with
  Atum World's `tools/measuring/lidar.py`, 390,715 points round the place. The hall's wall is 1.1 m nearer the court than
  the county's outline says, and 5.1 to 6.6 m high. The shed's walls stand 13.3 m apart, its eaves at 2.75 m, its ridge
  at 4.0 m, its false front at 4.3 m. The court is 39 m long and 3.5 m clear, not 4.7. Canopies and sails hang at 2.5 m
  over the first 9 m. The two canopies before the front are 5.9 by 4.4 m. The palm's crown is where the plan puts it.
- Outline of the hall and its corner, which is the origin of `plan.json`: Los Angeles County building outlines (LARIAC
  2020).
- Sizes of furniture: a six-foot picnic table, a counter of 1.07 m, a nine-foot longboard, tiles of 20 by 10 cm.

**Inferred from the café's own photographs** (blueyskitchen.com and its gallery, looked at and measured, never copied;
the numbers of the photographs are those of the list in the scratch folder, which is not in Git).

- The hall's wall: a concrete foot, galvanised corrugated sheet, a pale band under the roof, a pipe along the foot, white
  line drawings on the sheet (43, 53, 21, 71).
- The court: white picnic tables in a row, director's chairs, glazed pots, cream sails, string lights, a lean-to of cedar
  boards, white stucco on the shed with a grey door, barred windows and meters (12, 43, 05).
- The front: white boards laid flat with high windows under a false front, an open doorway, two hatches under a flap of
  corrugated sheet, the name over the door, two canvas canopies on steel posts with string lights, a picket fence (22, 23,
  28, 40).
- Inside: a counter with a teal tiled front and a dark top, a timber pastry case, a green board with the menu, shelves on
  brackets, urns, a red longboard, a concrete floor, lamps on cords (29, 13).

**Invented.**

- The name, the sign and the drawings (palms, a wave, a boat) are ours. The menu on the board is the old game's
  (`menus/surf-breakfast` in `src/builder/regions/california.json`).
- The hall's other three sides, the far end of the court, the rest of the shed, the bins, where exactly each pot and
  chair stands, the bays' paint, the hedge across the street.
- The side room's furniture, and all that the photographs do not show.
- Who is there: six of the game's ten standing people (Microsoft Rocketbox, MIT), where `make.py` puts them. Nobody of a
  photograph. Nobody sits: the game has no seated guests yet.
- Which plant stands in which pot. The kinds are near ones: a fan palm (9 m in the survey), a small grey-leaved tree, a
  bush and a climber, grown from scanned leaves of other plants.

## Rebuilding

From `places/bixby`, with Atum World's Python (numpy, Pillow):

```sh
# The block. The street tools need their node modules: run them where Atum World has them.
python3 sources/venues/sm_bubueys/crop.py ...                    # only after fetching the map anew, see its head
( cd ~/anka-world && python3 -m tools.streets.build $S/map $OUT/game/data/story/sm_berkeley $S/map/rules.json $S/map/changes.json )

# The place. ATUM is a checkout of Atum World with tools/interior/cafe.py: branch feat/court, 1e62e9f0, until it is pinned here.
python3 atum/tools/polyhaven.py restore sources/venues/sm_bubueys/scans
ATUM=~/Wanderlust-native/work/fable-engine python3 sources/venues/sm_bubueys/make.py rooms scans mural place
LEAVES=~/Wanderlust-native/work/trees/leaves python3 sources/venues/sm_bubueys/make.py plants      # 20 s a kind

# Pictures of every view at 8, 12, 16.6 and 18.6 o'clock, with draw calls and memory in numbers.json.
$GODOT --path game res://story/places/look.tscn -- --capture "$PWD/build/sm_bubueys/views"
```

`map/changes.json` says what was changed on the map and why: the hall and the shed are left to this place, and Berkeley
Street lies 5.7 m further north-east than the map has it, where the laser survey and the aerial photograph show its
asphalt.

## Light, season and wear

- **The season decides the court.** The hall is 6.6 m high and the court 3.5 m wide, and it runs north-east to south-west. With
  the sun 10 degrees south of the equator, as the story's clock has it (late October, or February), no sun reaches the court's
  floor at any hour. The café's photographs show sun on the floor under the sails and short shadows: they were taken in the
  summer half of the year, late in the morning or about noon. With the sun 20 degrees north (22 May or 23 July) it comes in at
  the mouth from eight o'clock, reaches the shed's wall at nine or ten, and lies on the floor about noon. `look.tscn` takes
  `--declination 20`. For a first morning that looks like the photographs the story's clock needs that, and nothing else.
- **What the sun throws back.** `sm_bubueys.gd` asks where the sun is, finds the patches of ground and wall it reaches (boxes for
  the hall, the shed, the canopies and the sails, which let three tenths through), and puts up to five lamps without shadows
  before the largest patches, in their colour. At night the same five are the string lights. Nothing is baked, so it holds at
  any hour and in both renderers. `level(eye)` gives the share of open daylight round a point, for `rig.local_level`: the
  picture opens for who stands in the shade.
- **Wear.** `make.py grime` draws `ground.jpg` (joints of the pours, cracks, mended squares, stains, dirt along the walls) and
  `wall.jpg` (what runs down, what splashes up, mended paint), our own, and they lie over the scans by a second layout.
- The corrugated scan has 61 ribs and is given as 2 m wide, which would be a rib every 33 mm. Sheet of this kind has one every
  76 mm, so it is laid 2.33 times as large. The two white scans are whitened in `make.py scans`: they came cream and pink.

## What it costs

Measured on 27 December 2026 with `look.tscn` on the Mac mini (M-series, 8 GB) at 1280 by 720, with the engine the story
branch pins (121a2f91), sun shadows in two steps, nine views at four hours each. Not measured: a browser, and an M2 MacBook
Air. The frame times below are a window that waits for the screen, so they say only that nothing was slower than that.

| | Forward+ | Compatibility | Limit |
| --- | --- | --- | --- |
| Draw calls, most in a view by day, with the sun's shade | 392 | 390 | 600 |
| Draw calls at night, lamps on | 180 | 178 | 600 |
| Triangles, most in a view, shade included | 311,000 | 311,000 | |
| Graphics memory, the whole viewer | 330 MB | 174 MB | 250 MB |
| A frame | 16 to 24 ms | 15 to 32 ms | 33 ms |
| Lamps without shadows | 8. Walls, ground and roofs are one mesh, which all 8 reach: at the limit, not over it | the same | 24, 8 a surface |
| Files the game loads | 8.6 MB | the same | 25 MB |

`views/forward.jpg` and `views/compat.jpg` show five views (Berkeley Street, the bay, the mouth, a seat, the counter) at 8,
12, 16.6 and 18.6 o'clock in each renderer, and the `.json` beside them has the numbers of every picture. The older game's
pictures of the same place are `lab/court/alley-after.png` and `terrace-after.png` at the root of the repository.

The pinned engine of this branch (da9b3ff) cannot draw the plants in Compatibility: its leaf shader asks for
`textureQueryLod`. The engine of the story branch can, and the numbers are from it.

## What is still not like the photographs

- It reads as a careful model, not as a photograph. Walls are clean where the real ones are stained, patched and cracked.
  The hall's sheet has no dents, no rust at the foot, no cut-out panels.
- The court is in shade all day in the story's season, which is right for a wall of 6.6 m beside 3.5 m of court. The café's
  photographs were taken with the sun in it.
- Plants are four kinds where there are twenty: no jasmine in flower, no succulents, no yucca, nothing that hangs.
- Nobody sits. The people are the game's ten who stand.
- Inside there is no light from the roof windows, no fan, no clutter of a working kitchen, and the counter is straight
  where the real one turns a corner. Furniture has plain colours, no grain.
- The neighbours are boxes of the map with heights from the county. There are no cars, wires, poles or signs on the street.
- No sound.

## Sources

| What | Maker | Address | Date | Licence | Use |
| --- | --- | --- | --- | --- | --- |
| Streets and outlines of the block | © OpenStreetMap contributors | overpass-api.de, `map/map.json` | 27 December 2026 | ODbL 1.0 | measured |
| Heights of walls, roofs, canopies, palm | USGS 3DEP, `CA_LosAngeles_1_B23` | usgs-lidar-public (EPT) | 2023 | public domain | measured |
| Outline and corner of the hall | Los Angeles County, LARIAC Buildings 2020 | public.gis.lacounty.gov | 2020 | public record of the county | measured |
| Aerial photograph to tell street from yard | USGS, The National Map imagery | basemap.nationalmap.gov | looked at on 27 December 2026 | public domain | reference only |
| What the place looks like | The café's own pages and gallery | blueyskitchen.com | looked at on 27 December 2026 | not part of the game | reference only |
| Surfaces: Asphalt 04, Concrete Floor Worn 001, Corrugated Iron 03, Painted Plaster Wall, Weathered Brown Planks, White Planks Clean | Poly Haven, makers in `scans/polyhaven.json` | polyhaven.com | 2026 | CC0 1.0 | stand-in for the real surfaces, in tones of our own |
| Leaves and bark of the plants: Foliage001, LeafSet013, LeafSet022, LeafSet024; Palm Tree Bark | ambientCG; Poly Haven | ambientcg.com, polyhaven.com | 2026 | CC0 1.0 | stand-in: leaves of other plants in the tones of these |
| The people | Microsoft Rocketbox | `game/assets/people/lookout/CREDITS.md` | 2020 | MIT, its notice comes with the game | other people than those who sit there |
| Furniture | Atum World, `tools/interior` | branch feat/court | 2026 | the engine's | drawn from measures |
