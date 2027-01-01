# Bubuey's and its block of Berkeley Street

The café where the story has breakfast on its first morning, in its court off Berkeley Street in Santa Monica, and the
real block round it. Everything here is rebuilt from `plan.json` and the map by the scripts beside it.

| What | Where |
| --- | --- |
| The numbers of the place, each marked M (measured), I (inferred) or V (invented) | `plan.json` |
| The block as town data, 22 streets and 25 buildings, 272 KB | `game/data/story/sm_berkeley/`, from `map/` |
| The café's rooms and the furniture of court and yard | `game/data/story/sm_bubueys/room.*`, `yard.*` |
| Where things are for the story, the views, the menu on the board, the drawings on the hall | `game/data/story/sm_bubueys/place.json`, `menu.json`, `mural.png` |
| The lane before the café: ivy, fence, studio, bins, wheel stops, worn ground, 1.4 MB packed without its pictures | `game/data/story/sm_bubueys/lane.*`, `link.png`, `lot.jpg`, from `street.py` and the shared `../streetside.py`; drawn by `game/story/places/sm_bubueys_lane.gd` |
| Two kinds of tree beyond the lane, 1 MB | `game/data/story/sm_bubueys/trees/`, from `trees.json` |
| Twelve kinds of plant, 2.5 MB | `game/assets/story/sm_bubueys/plants/`, from `plants.json` |
| Three people who sit, 0.9 MB | `game/assets/story/sm_bubueys/guests/`, from `guests/*.json` |
| The room's baked light, 1.4 MB | `game/data/story/sm_bubueys/room_light/` |
| Wear, the hall's drawings, the tiles' drawings, all drawn by `make.py` | `ground.jpg`, `wall.jpg`, `mural.png`, `tiles.png` beside place.json |
| Which dishes stand on the board, by their ids in `sources/words/menu-facts.json` | `names.json`, written by `make.py board` |
| What one hears, for the story to wire up | `sounds.json` |
| Six scanned surfaces, made small | `game/assets/story/sm_bubueys/scans/`, pins in `scans/polyhaven.json` |
| The scene the story mounts, and the script that draws the place | `game/story/places/sm_bubueys.tscn`, `sm_bubueys.gd` |
| A viewer that photographs it | `game/story/places/look.tscn` |

## For the story

Mount `res://story/places/sm_bubueys.tscn` where the town has the place: the scene is written in metres, x east and z
south of 34.03144 N, 118.46281 W, and **everything hangs on the scene's own position**. Scripts, shaders and plants hold
no place of the world: the views were photographed at zero and again at [-163.758, 47.68, -1182.714], where the story
mounts it, and are the same. Its own viewer opens the town `res://data/story/sm_berkeley` at zero. It has what
`story/shell.gd` reads.

- `Floors/ground`: the place is level, so one floor of 150 m lies over all of it at 0.02 m.
- `Solids`: 148 boxes, turned as the court is (44 degrees off the map's grid): walls, counter, tables, benches, chairs,
  pots, fences, the hall, the rest of the shed, the lean-to, the palm, the fence across the lane, bins, poles and parked cars. The doorway stands open, as it does
  there: no solid has `door`.
- `Anchors`, all Marker3D, turned as the court is (their X runs into the court):

| Anchor | What it is |
| --- | --- |
| `spawn` | on the street before the yard, where one arrives on foot |
| `bay` | the middle parking bay before the picket fence, court x -9.8: the middle of a car of 4.8 m, whose nose then stops 0.5 m short of the fence. `bay_yaw` in place.json turns a car that looks along -Z to face the café |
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
them. From the street through the gap of the fence to the door and on to the counter 1.5 m are clear, centred on `yard`
and `door`. `daylight(rig.sky_light() + rig.sun_light() * 0.3)` gives the leaves the day's light exactly, otherwise the place reads it
off the sun. Six people of `res://assets/people/lookout` stand about, if that folder is there, and three sit (`guests`). Twelve cars
of `res://assets/cars` are parked (`cars` in place.json), if that folder is there: in Compatibility only once the pinned
engine has `Distant.LOOKS` (Atum World feat/court 4e8e709a), because older ones draw them black there.

`level(eye)` gives the share of open daylight round a point of the world, for `rig.local_level`. `neighbours` in
place.json lists the walls of the school and the sheds that one sees from court, yard and bay, in court metres: the
script dresses them 0.14 m before the town's plain boxes. The town must leave out the hall and the shed themselves
(ways 425580178 and 425580465, as `map/changes.json` does). **The sun must throw shadows** (`rig.sun.shadow_enabled = true`): the shade of the hall is what the court looks like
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
- The lane (since 2 January 2027, from published street-level pictures, looked at and not kept; places to some decimetres, colours by eye): the hall's front of
  grey render with ivy falling from its roof, a fence of wire mesh under ivy and grass across the lane where a hedge stood before, slatted boards further on,
  the long low studio with its band of dark windows at the north-west end, blue bins, cones, wheel stops, poles in pairs with many wires, tall fan palms, pale cracked asphalt.
- Inside: a counter with a teal tiled front and a dark top, a timber pastry case, a green board with the menu, shelves on
  brackets, urns, a red longboard, a concrete floor, lamps on cords (29, 13).

**Invented.**

- The name, the sign and the drawings (palms, a swimmer, a wave on the hall; twelve small ones on the tiles) are ours.
  The menu on the board is not: it has the café's real names and prices (`sources/words/menu-facts.json`), by the owner's wish.
- The hall's other three sides, the far end of the court, the rest of the shed, the bins, where exactly each pot and
  chair stands, the bays' paint, and along the lane each leaf, crack, board and word, and which cars stand there.
- The side room's furniture, and all that the photographs do not show.
- Who is there: six of the game's ten standing people and three who sit, posed by the engine's `tools/people/seat.py`
  ([CAST.md](../../../CAST.md) for the five whom a private build replaces)
  (Microsoft Rocketbox, MIT), where `make.py` puts them. Nobody of a photograph.
- Which plant stands in which pot. The kinds are near ones, grown from scanned leaves of other plants in the tones of
  these: fan palm (9 m in the survey), olive, a bush, jasmine up the walls, yucca, agave, aeonium, lavender, dry grass,
  and monstera and a rubber plant inside. The ivy of the lane is made of LeafSet024. `hedge` in `plants.json` is no longer planted.
- The neighbours' faces (cream plaster, windows and doors on the school; plaster foot, sheet and roller doors on the
  sheds), the details of the poles and their wires, the parked cars, the plate by the side door, the cables.
- Inside: what stands on the shelves, the fan, the pipe, the basket lamps, the second glass case, the till. The skylight
  is where a photograph shows light from above, its size is a guess, and it is no hole: its light is baked, and a pale
  patch on the floor goes where the sun says.

## Rebuilding

From `places/bixby`, with Atum World's Python (numpy, Pillow):

```sh
# The block. The street tools need their node modules: run them where Atum World has them.
python3 sources/venues/sm_bubueys/crop.py ...                    # only after fetching the map anew, see its head
( cd ~/anka-world && python3 -m tools.streets.build $S/map $OUT/game/data/story/sm_berkeley $S/map/rules.json $S/map/changes.json )

# The place. ATUM is a checkout of Atum World with tools/interior/cafe.py: branch feat/court, until it is pinned here.
python3 atum/tools/polyhaven.py restore sources/venues/sm_bubueys/scans
export ATUM=~/Wanderlust-native/work/fable-engine      # feat/court 4e8e709a
python3 sources/venues/sm_bubueys/make.py rooms scans mural grime tiles place   # rooms bakes the room's light, 80 s; LIGHT=draft, 11 s
LEAVES=~/Wanderlust-native/work/trees/leaves python3 sources/venues/sm_bubueys/make.py plants      # 20 s a kind, twelve kinds
LEAVES=~/Wanderlust-native/work/trees/leaves python3 sources/venues/sm_bubueys/make.py lane place  # the lane and its trees, then places and solids
BLENDER=... SOURCES=~/Wanderlust-native/work/people python3 sources/venues/sm_bubueys/make.py guests   # Rocketbox files by hash, see guests/*.json

# Pictures of every view, with draw calls, memory and the time to the first picture in numbers.json.
# --hours 9,12.9  --only bay,seat  --declination 20  --at x,y,z (mounts the place elsewhere)  --without Plants,People
$GODOT --path game res://story/places/look.tscn -- --capture "$PWD/build/sm_bubueys/views" --declination 20"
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
  any hour and in both renderers. Compatibility tones each lamp by itself and adds, so there the five give four tenths
  as much. Paint keeps its real tone: desktop Compatibility burns out in the sun, the page does not (`renderer.js` of Atum World adds sun and
  sky before it tones them), so judge light in Chrome with `tools/story_browser_check.mjs --shots`, or in Forward+.
  Cloth glows a little on its underside with the day on its back. `level(eye)` gives the share of open daylight round a point, for `rig.local_level`: the
  picture opens for who stands in the shade.
- **The room is baked** (`tools/roomlight` through `tools/interior`, 7.4 million texels in 81 s): day through windows,
  doorway and skylight, and its lamps, which are on all day as they are there. Its surfaces take no light of the hour,
  so the sun cannot fall through walls in patches, in either renderer. `room.light(sky, lamps)` follows the day. People
  and loose things inside are on layer 2 with three lamps of their own.
- **Lamps.** Five without shadows out of doors (layer 1), three inside (layer 2). No surface is reached by more than
  five and the sun. Ground, hall, shed, front, things, street, shades and inside are separate meshes.
- **Wear.** `make.py grime` draws `ground.jpg` (joints of the pours, cracks, mended squares, stains, dirt along the walls) and
  `wall.jpg` (what runs down, what splashes up, mended paint), our own, and they lie over the scans by a second layout.
- The corrugated scan has 61 ribs and is given as 2 m wide, which would be a rib every 33 mm. Sheet of this kind has one every
  76 mm, so it is laid 2.33 times as large. The two white scans are whitened in `make.py scans`: they came cream and pink.

## What it costs

Measured on 27 December 2026 with `look.tscn` on the Mac mini (M-series, 8 GB) at 1280 by 720, summer sun (declination
20), sun shadows in two steps, eleven views at four hours each (9, 12.9, 16.6, 20.6). Not measured: a browser, and an M2
MacBook Air. The frame times are a window that waits for the screen, so they say only that nothing was slower.

| | Forward+ | Compatibility | Limit |
| --- | --- | --- | --- |
| Draw calls, most in a view by day, with the sun's shade | 488 | 476 | 600 |
| Draw calls at night, lamps on | 227 | 221 | 600 |
| Triangles, most in a view, shade included | 386,000 | 363,000 | |
| Graphics memory, the whole viewer with its town and sky | 380 MB | 218 MB | 250 MB in a browser |
| A frame, middle of all views | 18.5 ms | 23.8 ms | 33 ms |
| Building the place, then the first picture | 0.8 s, then 0.07 s | 0.6 to 0.7 s, then 1.9 to 2.2 s | |
| Lamps without shadows | 5 out of doors, 3 inside on their own layer: no surface has more than 5 and the sun | the same | 8 a surface |
| Files the game loads | 13.1 MB: data 7.9, plants, guests and scans 5.0, the block 0.3 | the same | 25 MB |

Forward+ holds more graphics memory than the browser's limit allows: it is the desktop renderer, the browser draws with
Compatibility. The first picture in Compatibility is the renderer compiling its shaders. Leaving out the plants saves
0.45 s of it, everything else of this place together 0.2 s; the rest is the viewer's town and sky. What was done for it:
leaf pictures at 512, every scanned surface one kind of material with one wear layer, the room one baked shader, the two
far cars plain. In Chrome it was not measured here.

With the lane, 2 January 2027, M2 MacBook Air, Compatibility on the desktop, 8:06, in the whole town (`tests/town_views.gd`), before and after:
the lane 569 and 594 draws, 0.89 and 1.12 million triangles; the front 732 and 757, 1.06 and 1.27; arriving 563 and 585, 0.93 and 1.15; from the car 570 and 592,
0.94 and 1.17; 246 and 260 MB of pictures. Not measured in a browser.

`views/forward.jpg` and `views/compat.jpg` (from before the lane was made) show five views (Berkeley Street, the bay, the mouth, a seat, the counter) at 9,
12.9, 16.6 and 20.6 o'clock in each renderer, and the `.json` beside them has the numbers of every picture. The older game's
pictures of the same place are `lab/court/alley-after.png` and `terrace-after.png` at the root of the repository.

## What is still not like the photographs

- It still reads as a model. Light is nearer now, material is not: the shed's wall in the court is grey concrete where
  the real one is white paint, the cedar of the lean-to is darker and redder, the hall's sheet is blue-grey and clean
  where the real one is warm, dented and stained at the foot. The ground has joints and stains, but pale ones.
- Shade is still cooler than in the photographs, in Compatibility more so, and its sky is a deep blue.
- In Compatibility the sun's shadow is coarse: at nine o'clock ragged patches of sun lie on the shed's wall under the
  sails. (In the pictures of `views/compat.jpg`, which are from the desktop, pale paint also burns out.)
- Inside: the room is dimmer and browner than the real one, whose walls are white in daylight. The tiles are a deeper
  teal. The baked shadow on the floor has a stepped edge. The skylight is a bright panel, at night too, and no hole. The
  counter's corner is there, the kitchen behind it is not. Plants inside are lit like those out of doors.
- Plants are twelve kinds, grown from leaves of other plants: no jasmine in flower, no bird of paradise, nothing that
  hangs from a basket.
- Who sits holds the arms stiffly, and the two women's hands end 3 to 5 cm short of the table. Nobody eats or talks.
- The neighbours' faces along the court are invented, and may stand decimetres off the story town's boxes.
- The lane: the studio is a storey too high, since the town's plain box behind it is; one of the town's own trees cuts into it. The date palm and the tiled house at the
  south-east end are missing. Cars far off are plain.
- No sound: `sounds.json` says what belongs where. Cutlery, voices, steam wand, grinder and fan are still to find.

## Sources

| What | Maker | Address | Date | Licence | Use |
| --- | --- | --- | --- | --- | --- |
| Streets and outlines of the block | © OpenStreetMap contributors | overpass-api.de, `map/map.json` | 27 December 2026 | ODbL 1.0 | measured |
| Heights of walls, roofs, canopies, palm | USGS 3DEP, `CA_LosAngeles_1_B23` | usgs-lidar-public (EPT) | 2023 | public domain | measured |
| Outline and corner of the hall | Los Angeles County, LARIAC Buildings 2020 | public.gis.lacounty.gov | 2020 | public record of the county | measured |
| Aerial photograph to tell street from yard | USGS, The National Map imagery | basemap.nationalmap.gov | looked at on 27 December 2026 | public domain | reference only |
| What the place looks like | The café's own pages and gallery | blueyskitchen.com | looked at on 27 December 2026 | not part of the game | reference only |
| Surfaces: Asphalt 04, Concrete Floor Worn 001, Corrugated Iron 03, Painted Plaster Wall, Weathered Brown Planks, White Planks Clean | Poly Haven, makers in `scans/polyhaven.json` | polyhaven.com | 2026 | CC0 1.0 | stand-in for the real surfaces, in tones of our own |
| Leaves and bark of the plants: Foliage001, Foliage006, LeafSet003, LeafSet010, LeafSet013, LeafSet019, LeafSet022, LeafSet024; Palm Tree Bark | ambientCG; Poly Haven | ambientcg.com, polyhaven.com | 2026 | CC0 1.0 | stand-in: leaves of other plants in the tones of these |
| What the lane looks like | street-level pictures of Berkeley Street | | looked at on 2 January 2027 | not part of the game | reference only |
| Letters on the lane's signs | Aileron, comes with Pillow | | 2026 | CC0 1.0 | as it is |
| The people, standing and seated | Microsoft Rocketbox | `game/assets/people/lookout/CREDITS.md`; files and hashes of the seated in `guests/*.json` | 2020 | MIT, its notice comes with the game | other people than those who sit there |
| Parked cars | the game's own `game/assets/cars`, credits there | | | as there | which cars stand there is invented |
| Furniture | Atum World, `tools/interior` | branch feat/court | 2026 | the engine's | drawn from measures |

## Checked on 27 December 2026

- Every view at four hours in both renderers, and three views again with the scene mounted at
  [-163.758, 47.68, -1182.714]: the same pictures, so nothing holds a place of the world.
- Atum World feat/court 4e8e709a: `tests/interior.py` and `tests/anka_lot.gd` pass, a far car drawn side by side in both
  renderers. `python3 engine.py` here: the pin is untouched (121a2f91).
- Not run: `tests/checks.json` of the Bixby place and its production build, which this place does not touch; a browser;
  the walk from the street to the counter with the story's own walker (1.5 m are clear by the numbers of `make.py`).
