# Streets from the map

One piece of a real town, from OpenStreetMap to streets, kerbs, pavements, lane paint, crossings, buildings, and lanes that traffic can follow.
Anywhere in the world, on either side of the road. Python 3.11 or later with numpy, shapely, mapbox_earcut and Pillow, and Node 20 or later for the lanes.

```sh
cd atum                                                                          # in a place. In this repository, its root
npm ci --prefix tools/streets                                                    # once
python3 -m tools.streets.fetch ../sources/map 40.8495 14.2555 40.8525 14.2605    # south west north east
echo '{"side": "right"}' > ../sources/map/rules.json
python3 -m tools.streets.build ../sources/map ../game/data/town ../sources/map/rules.json
```

The starter's game stands in that town as soon as `game/data/town` exists. If `game/data/place.json` names a `finish`, as that of a new place does,
the town is dressed at once: [tools/finish](../finish/README.md), which also needs opencv and scipy. A town built anywhere else stays bare. `addons/anka_world/streets/README.md` shows, walks and drives it.

Where OpenStreetMap has streets but few houses, or Overpass cannot be reached, `python3 -m tools.streets.overture` takes the same words as `fetch` and
brings the [Overture](https://docs.overturemaps.org/) edition from an open bucket, with outlines by Google and Microsoft where OpenStreetMap has none (needs pyarrow).
It has no lane counts, turn bans or pavement tags. In a quarter of Hanoi it had 5,845 buildings of which OpenStreetMap knew 1,759.
The map is kept without addresses, telephone numbers, web sites and parcel numbers, which people tag buildings with and nothing here reads. `python3 -m tools.streets.fetch --clean FOLDER` takes them out of a map fetched before.

The starter's game stands in that town as soon as `game/data/town` exists. `addons/anka_world/streets/README.md` shows, walks and drives it.

Keep `sources/map` with the place, `map.osm` included. The map changes every day, and a place must be able to be built again from what it
was built from. The same input gives the same files. The town gets a folder of its own: `build` refuses one that holds something else,
and knows its own by the mark in `town.json`.

## Real before guessed

The map knows where things are. It rarely knows how wide and how high. The report at the end counts both:

```
{"streets": 94, "lanes": 202, "buildings": 149, "heights_known": 8, "widths_known": 0, "tight": 9, ...}
tight: Example Lane (way/123) leaves 2.0 m between buildings
```

What it does not know becomes a stock number from `rules.json`, and **a stock number is a stand-in**. Replace it with a measurement, in the
order in which a player notices: the width of the streets they use, the heights of the houses in them, then the rest. Measure on an aerial
photograph with a known scale, in street pictures with solved cameras (`tools/vehicles/photos.py`), or with a tape. Each goes into a file of
corrections, by the name that the map gives the thing:

```json
{
  "about": "Widths off the national orthophoto of 2024, 0.1 m a pixel. Heights from photographs 3, 7 and 12",
  "remove": ["way/77"],
  "tags": {"way/123": {"width": "3.4", "sidewalk:both:width": "1.1"}, "way/456": {"height": "11.2"}, "way/789": {"building:levels": "4"}}
}
```

In Africa, Latin America, South and South-East Asia `python3 -m tools.streets.raster ../sources/map changes.json [known.json]` estimates heights from Google's
height raster (needs rasterio and pyproj) and compares them with every height that the map knows: in a quarter of Hanoi right in the middle, half or 1.6 times the truth for one in
five. Good for a skyline, not for a house that somebody stands in front of. It names what is too tall for the raster, which stops near 100 m. Outlines under 60 m2 that take their height from a taller neighbour, or that would be over three times as high as wide, get 3 m and a `height:why`. `heights_estimated` in the
report counts them apart from what is known.

Two more correct where a building is: `"shift": {"way/12": [5.0, -1.5]}` moves a whole outline so many metres east and south, and `"outlines": {"way/13": [[lon, lat], ...]}` draws it anew.
`aside` is the same as `shift`, written by `straighten.py` for a house that it took out of a road. Neighbours that share a wall go together if both are moved by as much, and a fence at a corner stays.
Both are for outlines, not for roads. An older file that has corners of houses in `move` goes on working; once one of those houses gets a `shift`, run `straighten.py` again. Shift all outlines of a relation, not one.
[tools/houses](../houses/README.md) finds those that lie beside their houses.

Where the whole map lies aside, because its picture did, say it once: `"frame": [{"ring": [[lon, lat], ...], "by": [0.73, 0.81]}]` moves every outline of a building inside the ring that has no correction of its own, and `"roads": {"way/14": [0.73, 0.81]}` whole roads with
their joints. A joint in the middle of a street that stays slides along it. Compare a few dozen houses with a laser survey first: if all lie aside by as much, it is the picture.
Drives and ways through car parks go along with the houses between which they lie, or they lead through a wall. `"way/15": [0.73, 0.81, 0]` leaves the joints of one where they are, for a gate beside a crossing: both become one crossing if they come too near.

What was set beside the lanes does not move along. `envelope.py` knows what a car needs there: set trunks and posts with `Way(lanes).aside(place, thick, free)`, write everything solid down with `save(FILE, parts, tight(lanes, walls))`, and name that file as `stands` in the
rules. Each build then compares, and says after it is done which lanes have less room for a car than the file knows, and for which trunk. A lane that was tight before is no error: a car parked in it closes it for traffic. `python3 -m tools.streets.envelope TOWN FILE` asks again without a build.

When choosing props, `way = envelope.Way(lanes)` can also find **every** wall that makes a lane tighter. For example, after picking parked cars, try shorter ones for the indices in `np.unique(way.obstructions(envelope.boxes(cars), known) // 4)`. Recheck after moving them. Use the same rounding as `save` for comparison with a saved plan. The query reuses the body's swept paths and keeps one integer per sample to identify the lane. Its temporary memory grows with the number of nearby wall and sample pairs, so query one block at a time. It only checks clearance in plan. The caller supplies height filtering and the rules about kerbs and fixed objects.

Give it as the fourth word to `build`. A name that the map does not have is an error, so nothing is corrected in vain.
`corners` names turns that a car cannot make because of a house, though the streets are wide enough. Cars then stay out of them, which can cut off a street:
correct the outline or the lane if real cars turn there. `overlap` names streets that the map draws closer together than their lanes are wide, as the two halves of an
avenue often are. Those who drive there pass through each other's sides. Where the streets are really narrower, measure their `width`. Where the map's lines are too
close, only moving them helps, best in OpenStreetMap itself: `placement` is not read yet. `broken` in the report names streets and houses of which the extract holds only a part: a gap is left there, and a yard may be built over. Whatever is right for
everybody is better corrected in OpenStreetMap itself.

`"flush": [[[lon, lat], ...], ...]` are yards that lie as low as the street, without a kerb: a town otherwise raises every block behind its pavement. Give it for a forecourt that cars drive onto, and for a place whose floor lies on that of the town.

`"holes": [[[lon, lat], ...], ...]` are left empty, for a place that brings its own ground, street and houses out of a better survey. Mapped trees inside go, and a house goes if at least half of it stands there. Lanes go on through, so cars find the way.
The game tells feet and wheels how high it is there: `town.footing.places.append({"at": rect, "height": callable})`. So that both meet, give the same ring to `level` in the plan of [ground.py](../measuring/ground.py) with that survey as its `heights`.

| Tag | Means |
| --- | --- |
| `width` on a street | Kerb to kerb, all lanes and parking together |
| `sidewalk:left:width`, `:right:`, `:both:` | The pavement alone |
| `height`, or `building:levels` | To the roof's edge, in metres, or storeys of `storey` metres |
| `area:highway` on an outline | Asphalt beyond the width of the street: a bay, the drive before a hotel, an odd junction. No lane leads there |
| `overtaking=no` | The line between the two directions is whole and double, where it is broken elsewhere |
| `lanes`, `oneway`, `turn:lanes`, `maxspeed`, `parking:both`, `motorcar`, `motorcycle`, `access`, turn restrictions | As [described](https://wiki.openstreetmap.org/wiki/Key:highway) |

`rules.json` holds what is usual in a region: the driving side, which has no default, kerb height, storey, usual widths and speeds, paint, how
round a corner is, and `plots`: tags of outlines that are the ground of a school, a temple and so on, for [tools/grounds](../grounds/README.md). A place gives only what differs. Look the numbers up in the country's road standard and write down which one it was.

## Strips set into the ground

Use `paint` on a traced street for lane markings. A rail crossing or a border that continues across a raised footway can span several original finishes. Put `inlays` in the map corrections file. Give each line as pairs of longitude and latitude, with the width in metres.

```json
{
  "inlays": [
    {"line": [[1.0, 1.0], [1.0, 1.001]], "width": 0.07, "over": ["road", "concrete_road"], "finish": "rail"},
    {"line": [[1.0, 1.0], [1.0, 1.001]], "width": 0.18, "over": ["road"], "finish": "dirt"}
  ]
}
```

The first matching strip owns the overlap. Each takes the host surface's slope and height, even when the same line crosses a kerb. A level crossing also needs a `flush` polygon where the tracks cut through an otherwise raised island. A strip does not lower that island, remove vertical kerbs or change vehicle routing. It affects only the horizontal surface triangles named by `over`.

The builder splits triangles before writing a section. This adds vertices along each edge and costs polygon intersections at build time. With a sheet, matching materials share the same draw. Without a sheet each new finish can add one draw per section. There is no extra surface or texture layered on top. Use the town's existing finish names and leave enough width to survive the millimetre grid. For an incremental rebuild, `sheet` in the rules can be the previous town's ordered list of finishes in place of `true`. This keeps their texture-coordinate slots stable and appends new names, up to 32 in all.

`tests/streets.py` checks a quarter on level ground and one rotated on a slope. It reads the final GLB triangles, the material indices of a packed sheet and the unaltered walking levels, walls and lanes.

## Streets traced over a photograph

A map knows a street as a line and a number of lanes. Where a place is to look like itself, `"traced": "traced.json"` among the corrections names what somebody read off an aerial photograph of it: both kerbs, where the pavements end, islands and verges,
every painted line, arrow, word and crossing, each as metres along a line and metres to its left. The head of [traced.py](traced.py) lists what it can say. The ways of the map that the street stands for move onto it, so that traffic keeps to
the real lanes, their own shapes and paint are left out there, and side streets open into the real kerb with a round corner. A `surface` makes it a street of concrete. `python3 tests/traced.py` holds it to an avenue on the right and to a bending lane on the left.

To trace one: pull the photograph straight along the line, into a long picture with a scale, and read the numbers off it. Lay the finished lines over the photograph before you build. Kerbs under trees are a guess between two places where they show.

## The ground in one sheet, with the colours of a photograph

`"sheet": true` among the rules puts all ground of a section, paint included, into one surface: one draw call in place of ten. Then

```sh
python3 -m tools.streets.coloured ../game/data/town PHOTOS --pixels 128 --known road=0.12 pavement=0.33
python3 -m tools.streets.cracks ../game/data/cracks.png
```

`--known road=0.113,0.122,0.125` says the colour of a kind as well, and the tint of the photograph's hour goes out of all its pictures. Take it from a finer photograph, beside white paint: whatever makes the paint grey makes the asphalt right.

gives each section a small picture of how worn, patched or dry its ground is, 1 kB each, from photographs that may be shipped (NAIP is in the public domain). Cars, crowns, shade and paint are taken out of it, and what is usual for asphalt changes from section
to section without a step. `streets/sheet.gd` of the addon draws it, with grain, cracks, joints and tufts of its own. `"houses": false` leaves the plain boxes out, for a town that gets better houses. `"drawn": "FILE"` then says where those stand, so that the ground is solid
below them and nowhere else: `{"gone": ["way/7"], "houses": [{"id": "home/0", "rings": [[[lon, lat], ...]], "height": 5.2}]}`, FILE beside the map. `gone` are outlines of the map that nobody draws any more; what is not named stays.
A lane that a car could take between the houses of the map has to have that room between the drawn ones as well, or the build stops and says where: one of the two is wrong, the wall or the line of the lane.

### Gardens

`gardens.py` says what of the open ground is lawn, bed or paved. A survey (`seen`) knows that to half a metre and not below trees, so a drive is drawn straight from the gate of a garage to the asphalt, a path from the door to the pavement, a bed along the walls and the lawn between
them, if the survey saw one. `apron` lowers the kerb at the end of a drive. Each section gets one picture of 256 points that holds the distance to the nearest edge, not the ground itself: edges stay sharp to a few centimetres from 2 to 4 KB a section. Give its folder to
`sheet.gd` as `gardens` before `dress()`. One picture more in `sheet.gdshader`, black where nobody gives one. `verge` and `trees` plant the strip between kerb and pavement. `barriers` are the hedges and garden walls that stand there: no drive and no path goes through one.

### A page that fetches its sections on the way

`colours.bin` and `yards.bin` hold the pictures of the whole town. Where a page moves the files of far sections out of its first download, `python3 -m tools.streets.carry TOWN FOLDER GARDENS` moves their pictures along, into the files of the sections in FOLDER, and leaves those of the near ones. In Wanderlust that was 1.7 MB of the first download.

## Only the way between two places

Where a drive leads through a town, build the streets it takes and what one sees from them, not the district. First all of it on the level, to find the way that cars can really take, there and back; then a strip beside it:

```sh
python3 -m tools.streets.build MAP WHOLE MAP/rules.json                              # minutes, and only once
python3 -m tools.streets.ways WHOLE -118.4563,34.0097 -118.4627,34.0317 --out route.json
python3 -m tools.streets.strip MAP STRIP route.json --wide 160 --houses 80           # streets, and houses, so many metres from it
python3 -m tools.streets.build STRIP TOWN MAP/rules.json                             # put heights.npz in STRIP, in its own frame
```

`ways` considers the four nearest car lanes within 60 m of each point. It measures from the projected start to the projected end, along the direction of travel. The strip has its own origin at the middle of its box. Make any height grid for that origin.

3.5 km through Santa Monica went from 1,400 sections and 26 MB to 399 and 13, on real ground, in half a minute. Ask `ways` again of the strip: a turn that went out through a street which is gone now is told as an error, or as a longer way.
A laser survey has no ground below large roofs. `"under": 120` in the plan of [ground.py](../measuring/ground.py) fills such holes from around them. A grid of 8 m is enough for streets: 4 m doubled the size of the town.

## Ground that is not level

Put `heights.json` beside the map: `{"cell": 8, "x": -240, "z": -240, "columns": 61, "rows": 61, "y": [...]}`. Metres east and south of the
middle of the box, rows from north to south, and the grid covers the box. Take bare ground, not the tops of roofs. See SOURCES.md. Without that file, `heights.npz` as `tools/measuring/ground.py` writes it does as well. Heights with holes are refused. Data at 30 m is
no street level in a dense town: level ground is then the better guess.

With `"country": true` in the rules the ground around the roads comes along, as `land.bin`, and the roads are graded into it: level across, smooth along, with cuts and banks. Bridges in the open keep the
height that was measured for them. Gravel and earth are then drawn as such and without paint. A town does that with `"dirt_roads": true`. With `"concrete_roads": true` what the map calls `surface=concrete`, often the deck of a bridge, gets the finish `concrete_road`. A pavement is raised by itself there, while in a town
the whole block behind it lies as high. This part needs scipy as well. [tools/landscape](../landscape/README.md) has the order of work, `straighten.py` for roads that the map draws beside themselves, and `bridge.py`.

On a large height grid the grader first visits blocks of 16 by 16 cells. It tests the individual cells only in blocks touched by a road or a bridge. The tests still include a corner or edge contact and keep the full resolution of the supplied ground.

**Few houses in the country have a height on the map.** `"above": "../growth.npz"` in the rules, from the folder of the map, names a laser survey of how high things stand on the ground (`tools/measuring/ground.py`, as for
`landscape/growth.py`). A house without a height or storeys then gets that of its roof, `known: laser`. Where a wood hides it or it was not yet built the guess stays, so set `storeys` to what is usual there: the usual 2 to 4
are a town's.

**Or longer.** Many a line ends over the slope below the bank. `crossings.py` then makes the bridge longer along the road, up to 25 m, and the road beside it shorter, and says by how much. Run it again after straighten.py, which writes the lines anew.

`python3 -m tools.streets.profile ROAD.json SOURCES STRETCHES "ref=CA 1"` then goes down the road that was built and names what is missing of it or too steep.

**A bridge without a `layer` is one all the same** in open country. Many a map forgets the tag, and the ground would then come up to the road all along it. One with another road below it stays on the ground, because a bridge over a road is left out here. A path below it, or a drive or a track below a road that leads somewhere, is left out instead, from the last place where it meets another way.
**A bridge is often shorter than its line on the map.** `decks` among the corrections, `{"way/1": [[lon, lat], [lon, lat]]}`, says where it begins and ends. Before and after it the road lies on the ground. `crossings.py` finds that
out by itself: it matches the map's bridges with the [National Bridge Inventory](https://geodata.bts.gov/) of the USA for year, spans and widths, takes the height of the deck from a laser survey, and writes a plan for `bridge.py`.

```sh
python3 -m tools.streets.crossings crossings.json FOLDER        # after straighten.py, before build.py
```

It names arches and trusses and leaves them to you: they are what people come to see. An old bridge has often been drawn in the journal of its builders: lay that drawing over the laser points, and what the deck hides from above is known as well.

**A hung bridge** is `suspension.py`, by itself and without a town: `python3 -m tools.streets.suspension SHEET.json OUT`. The sheet holds what a laser survey and the owner's printed numbers give: the road's line, the cable's saddles and the sag of each span, the towers' stages, struts and bracing, piers, pylons, an arch under the approach, bents, anchorages, lamps, and `near`, where somebody stands. There every bar is a box; everywhere else ropes and bars are strands that the game's shader keeps a dot wide and fainter, so nothing flickers at a kilometre. Find the towers' middles from the faces of their legs high up, where nothing else stands: a housing for painters or a lift on one side moves a middle taken from all points by metres. Fit the sags to the laser's cable, each span by itself: the side spans of a real bridge do not hang as its main span does. `addons/anka_world/streets/suspension.gd` reads the result. `tests/suspension.py` has two invented sheets to start from. An anchorage may step in towards its top and show its pours and upright strips (`steps`, `lifts`, `ribs`); a tower near the eye shows the seams of its cells (`cells`).

**The edge of a country road** is `roadside.py`, after `build.py`: `python3 -m tools.streets.roadside town/network.json MAP OUT/roadside.json [RULES.json]`. MAP is the map's folder with its survey, or the `town` that `build.py` made, whose ground is what the game shows and is still there when the survey is gone. No map has the gravel beside the lanes, the grass, the rails or the posts with reflectors, but a road's authority sets them by rule, and the rules with the lanes and the ground say where they are: a rail where the ground lies `drop` metres below the road `within` so many metres of it, delineators as far apart as the curve's radius allows (MUTCD, table 3F-1), stones where a bank was cut, a verge as broad as the ground stays level, nothing on a bridge or across the mouth of a side road. The rules are a region's, under `roadside` in the map's `rules.json` or once for a road of many maps in RULES.json. Rails by drop alone are a guess: where a survey or a map has them, take that. `tests/roadside.py` builds an invented pass where they drive on the left. `streets/roadside.gd` lays the sheet.

**A road below a roof**, for the stones or the snow that slide over it, is `gallery.py`. It takes a plan much like a bridge's and writes the same files. Read the roof, its edge and the steps of its end walls off laser points: the ground model below it is often older than the roof, or
has the roof as a hill. Give `growth.py` the same plan as `galleries`, or it plants a wood on it.

```sh
python3 -m tools.streets.gallery PLAN.json MAP_FOLDER TOWN OUT      # OUT is one more folder beside the bridges
```

`route.py` gives the line of a long road by its numbers, `{"CA 1": 1.0}`, for `tools/landscape/onward.py` to cut into stretches.

### A bluff beside the street

Eight metres between two heights are enough for streets, and make a ramp of a cliff. Two tools keep both true:

- `tools/measuring/ground.py` lays the street in a bed that is level across. The bed has to be wider than the street by 1.4 steps of the grid on each side, or the cliff still pulls at the kerb. Where two such beds reach into each other, `edge`, half the width of each street, gives every point to the nearer one.
- `python3 -m tools.streets.bank PLAN.json TOWN OUT` draws the cliff itself every metre and a half out of a laser survey, in a hole that `"holes"` among the corrections leaves for it. It comes down to the town's ground along its rim, or ends upright at a wall where the plan says `sheer`. The head of [bank.py](bank.py) has the keys;
  `addons/anka_world/streets/bank.gd` shows it, tells the ground of its walls, and tells whoever plants on it how high it is.

`python3 tests/bank.py WORK` holds both to a slope of 18 m in a flat town and to a hollow in a hilly one.

## What comes out

| File | Holds |
| --- | --- |
| `town.json` | The sections, the slope, trees, the rules and corrections used, the report, who made the map, and a mark of the tools that built it (`stamp.py`) |
| `s_X_Z.glb.bin` | One section of 64 m, one mesh for each finish: `road`, `pavement`, `path`, `kerb`, `line_centre`, `zebra`, `wall`, `roof`, `grass`, `water`, `ground` and so on. The layout is in metres |
| `levels.bin`, `walls.bin` | What every square decimetre is, and the outer walls, for feet |
| `network.json` | Lanes and turns with direction, width, speed, right of way, phase of the lights, and which turns cross |
| `buildings.json` | Each building with height, where that number came from, and `fronts`: every wall that faces a street, left to right as seen from it, with the street's name |

`fronts` is where a real house front belongs. The walls themselves are plain. Photograph the row, take its proportions and materials from there, and put
the front on the segment. A real front made for one wall is worth more than a pattern repeated over a street.

## Limits

- One level. Bridges over water are flat and have no parapet, a bridge over a street and tunnels are left out and named in `other_levels`. Look at that list: a road that lacks its bridge ends there, and everybody turns round. A street that joins at the end of a bridge is not below it.
- Flat roofs, no `building:part`, no arcades. Buildings that start above the ground are left out.
- No overhead wires or parked cars in `build.py` itself. Trees are listed, not planted. Street furniture and road signs are built as a separate pass (`tools/streets/furniture.py`, below).
- A one-way street that riders may use both ways (`oneway:motorcycle=no`) is one-way for all.
- About 4 km on a side at most in one go, and 12 seconds to build a large one.

## Street furniture and road signs (`furniture.py`, `signs.py`)

```sh
python3 -m tools.streets.furniture MAP_FOLDER TOWN_FOLDER COUNTRY OUT_FOLDER [OVERRIDES.json]
```

Sets road signs, bus stops, lamps, hydrants, benches, bins, bollards, utility poles, manholes and kerb drains from the map (`map.osm` from `fetch.py` or `overture.py`) and the built street network (`network.json`, `levels.bin`, `walls.bin`). `COUNTRY` is a code (`vn`, `us`, `gb`) or path to a country rules JSON file in `addons/anka_world/streets/furniture_standards/`.

- **Mapped vs derived**: nodes tagged in OSM (`bus_stop`, `street_lamp`, `fire_hydrant`, `bench`, `waste_basket`, `bollard`, `traffic_signals`, `stop`, `give_way`, `traffic_sign`, `power=pole`) are placed as `"source": "map"`. Missing items demanded by country rules (give-way or stop signs at unsignalled minor-to-major junctions, speed-limit signs after junctions, no-entry signs at one-way exits, crossing signs, street nameplates, bus-stop poles and route plaques, street lighting, hydrants, benches, bins and drainage covers) are derived and marked `"source": "derived"` with `"why"`.
- **Country rules as data**: shapes, sizes, colours, post style, mounting height, kerb offset, driving side, speed unit, language templates and clearances live in one JSON file per country (`vn.json` QCVN 41:2024/BGTVT, `us.json` FHWA MUTCD 11th Edition, `gb.json` UK TSRGD 2016), with every number labelled `published`, `estimated` or `stand-in`.
- **Sign atlas**: `signs.py` draws every needed sign procedurally from published dimensions into one lossless WebP atlas (`signs.bin`) using bundled SIL OFL 1.1 fonts (`assets/finish/common/fonts/`) or geometric stroke letters when `font` is `null`. No pictures are copied.
- **Clear paths**: rejects placements on vehicle lanes or swept car envelopes (`envelope.Way`), pedestrian crossings and wheelchair kerb ramps, driveways (`highway=service`), building doors (`entrance`/`door`), narrow pavements below the country's minimum clear footway width, building walls, tree trunks, or overlapping solids, and verifies unobstructed driver sightlines for directional signs. Every dropped candidate is counted in `dropped_counts` and named in `dropped`.
- **Cost & limits**: on an invented 4x4 block town (529 items, 84 signs), build time is `697–807 ms` (3 runs on Apple M2; `883–1271 ms` cold). Needs `numpy`, `shapely` and `Pillow` only. Does not place custom building-site hoardings, beach huts or sports courts (those stay in place-specific recipes). `tests/street_furniture.py` checks a dense right-hand old quarter (`vn`), a wide left-hand boulevard with driveways (`gb`), `us` sign rules, determinism and 9 hand-injected faults.

## How it is made, and why so

[osm2streets](https://github.com/a-b-street/osm2streets) (Apache 2.0, pinned in `package-lock.json`, not copied here) knows how lanes and junctions are tagged
in many countries. It is asked for that alone: it uses stock widths, and always drives on the side of the country it finds. Every shape is therefore made
here, from the widths in the tags, corrections and rules. [OSM2World](https://github.com/tordanik/OSM2World) (MIT) makes finished models of whole
towns. It was not used because the same definition must also carry feet and traffic. Overpass serves the map.

The map is © OpenStreetMap contributors under the [ODbL](https://www.openstreetmap.org/copyright). Show that credit in the game. What this tool writes is a
database derived from it: whoever gets the game may ask for it under the same licence. Keeping `sources/map` and the result public settles that. Do not mix in
data whose terms forbid it.

## Beside the road: car parks, forecourts, yards

`lot.py` makes one from a laser survey and a plan drawn over aerial photographs: surfaces with their real slopes under the parked cars that hide them, kerbs with dropped
stretches, stalls that a car can stand in, arrows, hatching and signs of access. Everything is laid out in metres along the road and out from it, so it follows a bend.

```sh
python3 -m tools.streets.lot fit plan.json sheets.json          # reads the survey once. Keep the file with the place
python3 -m tools.streets.lot make plan.json sheets.json lot.json
```

The head of the file lists all that a plan can say. `python3 tests/lot.py` holds it to an invented yard on a slope beside a bend.

### The yards of a whole street

`yards.py` writes such a plan from a rough one. Draw each yard as a few corners over the photograph, over its houses and into the hill, with its finish, its rows and where one drives in:

```sh
python3 -m tools.streets.yards yards.json plan.json             # `{"sheets": {}}` in none.json: these yards need no survey
python3 -m tools.streets.lot make plan.json none.json lot.json
```

It takes the houses out, the hill that is drawn higher than the yard, and a pit round every trunk. Where the hill was cut stands a low wall. Entrances cross the pavement and come down to the road, into a
lowered kerb or, with `apron`, before one that runs through. Of a row those stalls stay in which a car has room, and it says when somebody who turns in stands before a tree or a parked car after less than 5 m.
What it needs to know is outlines of houses, the ground **as it is drawn**, and trunks, all in the world's metres. The yards are flat: one with a slope of its own is a plan for `lot.py fit`.
`python3 tests/yards.py` holds it to shops on the left of a bend under a hill and to a works yard on the right of a straight road without one. In Malibu 31 yards along 2.7 km take
7 seconds to make.

## The surface of a road

A scan of asphalt repeats every two metres, and so does its crack. `worn.py` takes what a road looks like from a photograph of that road:

```sh
python3 -m tools.streets.worn plan.json OUT --look      # OUT/worn.webp, OUT/worn.json, and pictures of the photograph above what was read
```

The head of the file lists what a plan can say. Look at the pictures: what has the colour of a road and is none, the bed of a lorry above all, goes into `hide`. Name in `paint` where your place paints its unbroken lines, and the
photograph is moved sideways until its own lie there. Best is a photograph of 0.1 m a pixel. At 0.4 only lanes and large patches are left. What was hidden is a guess, and `seen` in worn.json says how much was not.
`streets/worn.gd` of the addon shows it. `python3 tests/worn.py` holds it to a highway on a bend and to a lane without paint.

### Its kerbs

Where one may not stop, where one drives in and where the pavement begins gives a street its order, and none of it is on a map. `kerbs.py` reads it off the same photograph:

```sh
python3 -m tools.streets.kerbs plan.json OUT --look     # OUT/kerbs-N.jpg: both kerbs pulled straight, with a ruler and the places that are red or yellow
python3 -m tools.streets.kerbs plan.json OUT            # OUT/kerbs.json
```

A person looks and writes into the plan where a kerb is painted and where it is lowered. The tool then finds the ends to a hand's breadth, says how much of the paint is left, and names every run in which it cannot find the colour.
It compares colours and not light, so shade does not matter. The photograph wants 10 cm a pixel or finer. `streets/kerb.gd` of the addon draws the result, with the sizes of the road authority's own drawing.
`python3 tests/kerbs.py` holds it to a bend with fresh, worn, shaded and missing paint beside a red roof, and to a straight lane with a blue run.
