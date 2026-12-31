# Open country

A stretch of road through hills or along a coast, out of surveys and photographs: the ground, what grows on it, the sea, the bridges and everything as far as one sees.
`addons/anka_world/landscape/` draws and walks it. First used for Bixby Creek in Big Sur, whose `sources/` hold a plan for each step below.

| Step | Tool | Gives |
| --- | --- | --- |
| 1 | `tools/streets/fetch.py` | The map |
| 2 | `tools/measuring/ground.py` | Heights of land and bed at 2 to 4 m, `heights.npz` beside the map |
| 3 | `tools/measuring/aerial.py` | The aerial photograph on the same metres, with infrared if there is any |
| 4 | `tools/streets/straighten.py` | Corrections that lay the map's roads where the photograph has them, under their yellow line if there is one (`paint`). The deck of a bridge goes in as measured |
| 5 | `tools/streets/build.py` with `"country": true` in the rules | Roads that lie in the ground as roads do, with cuts and banks, and `land.bin`, the ground around them |
| 6 | `tools/streets/bridge.py` | An arch bridge from its measures, or a deck on beams and columns. `tools/streets/crossings.py`, before step 5, writes the plans of plain ones out of an inventory of bridges and the laser survey |
| 7 | `colour.py` | The photograph without its sunlight and roads, as the colour of the ground. With `shade`, what lies in deep shadow takes the colour beside it |
| 8 | `growth.py` | Trees and scrub where a laser saw them, as high as it saw them. Crowns beside a road are as narrow as somebody would cut them, unless the kind is `lifted` over the lanes. `under` lets ferns and their like stand below the trees, in drifts, more of them on the shady side. For a town: `closed` finds trees in hedges and woods, `slender` tells palms and narrow cypresses by their shape, `walls` keeps crowns out of houses, `asphalt` brings their green to what it is, and without `scrub` it writes trees alone `known` takes trees that somebody has counted, such as a city its street trees, with their kinds: each gets the crown that the laser saw at its place, and the others are guessed as before. `lanes` says where asphalt is, so that a tree in the island between two lanes is not moved to the kerb. `shared` deals all crown that the laser saw out among the trees that are drawn: before, what hung between two of them or over the road was missing |
| | `crags.py`, after step 2 | The sheet of how high plants stand, without the bare tips of rock that it takes for trees |
| | `thin.py`, after step 8 | The survey of step 8 kept only within so many metres of the lines that somebody travels, in squares (version 3 of the file), with every tree: for a browser, whose memory two whole surveys of a wide country would fill. `planting/growth.gd` reads it like the whole one |
| | `falls.py`, before step 8 | The way of falling water, from the edge and the foot that a survey has: free fall or sliding on the drawn rock, its density, and where it runs off. `growth.py` keeps plants out of it with `falls`, and scrub and the floor of a wood off the beaches of the map with `beaches` |
| 9 | `tools/planting/grow.py` | The plants themselves, from scanned leaves |
| 10 | `far.py` | Hills out to 24 km and their colour from a satellite. Along a road `hills` in the plan of `onward.py` gives every fifth stretch or so a sheet of its own |
| 11 | `shore.py` | Where the sea breaks and how open each stretch is to the swell, for `audio/coast_sound.gd` |
| | `swell.py`, after step 5 | How the swell bends over that bed: how much later its crests come to each place than over deep water. The sea then breaks along a coast and not across it. Always for the whole road at once, or crests break off at the lines. Two seconds for 5 km, and 0.1 to 0.5 MB |
| 12 | `tools/measuring/along.py` | The road pulled straight with a ruler along it, to read off what stands beside it, such as parked cars |

`heights.py` packs the heights of steps 5 and 10 to a fifth of their size. Files made before 24 December 2026 have to be made again.

Every tool explains its plan at the top of its file. All take paths from the folder of the plan, and give the same files for the same input.

```gdscript
land.material = Ground.surface(scans, photo, frame, names)     # landscape/ground.gd, scans from tools/polyhaven.py
land.open(town.plan.land, "res://data/town")
town.footing.beyond = land                                     # feet and wheels go on where the streets end
sea.setup(level, land.picture(), land.frame(), photo, frame)   # water/sea.gd
coast.setup(bank, shore, land); coast.swell(1.6, 110.0)        # audio/coast_sound.gd
growth.open("res://data/growth.json", land)                    # planting/growth.gd
scrub.open("res://assets/plants", {}); scrub.take(growth, "scrub", growth.low)
for mat in [land.material, far.material, sea.water, scrub.afar()]:
	rig.bind(mat)
	mat.set_shader_parameter("anka_air_share", 1.0)            # the air between the eye and the hills
```

## A long road

For a road of a hundred kilometres nobody writes these plans by hand:

```sh
python3 -m tools.streets.route route.json line.json             # the line of the road, by its numbers
python3 -m tools.landscape.onward onward.json stretches 3       # the next three stretches: all plans of the steps above, for each
```

`onward.py` finds the newest photographs and laser surveys itself, in the USA. `"more": {"ID": {"west": 960}}` gives a stretch the ground of a landmark that stands off the road. Look at each from above once: that is how one finds it. Each stretch then takes about five minutes and some 32 MB in the game. `addons/anka_world/onward/` plays them without a stop between.
On dense stretches put `"lengths": {"headland": 2176}` beside `long`. Each named span is a positive multiple of 64 m along the exit axis, before allowing for bends. Other stretches use `long` as before. Rebuild from the first changed cut onward and check both neighbours. Keep enough road for the 500 m aims and enough time to load the next stretch at speed. Smaller packs mean more frequent joins.

The first stretch of a road deserves your time and eyes: its rules, colours and plants (`style`) go for all that follow. After that look at each stretch from the car and at its tallest things from the side.

## What to look at

1. **The road over the photograph**, after step 4 (`along.py` pulls it straight). The map was up to 8 m beside the road in Big Sur. By the edges of its asphalt the road came back 2 m beside
   itself for half of its length, since verges and gravel look like asphalt from above. By its yellow line it lies within some 0.3 m, wherever the paint can be seen.
2. **The bridge from the side**, beside a photograph. Take the laser's points along the deck for its measures, not the height model: that one leaves bridges out.
3. **The colours beside a photograph from the ground.** An aerial photograph is stretched for the eye and comes out twice as bright as ground is.
4. **The plants from afar.** If they look like pebbles they are too round, too far apart, or lit as single balls. Scrub closes into a cover, and shades itself.

## How well it does

On two invented coasts (`tests/country.py`) roads come back within 0.5 m in the middle and 1.3 m at most. On two more, with a wide shoulder on one side only (`tests/along.py`), they are 3 m off without the yellow line and 0.05 to 0.16 m with it, 0.6 m at most. Trees come back within 3 m and a quarter of their height, and the colour of a road is gone to 12 %.
At Bixby Creek a car crosses with none of its four wheels more than 0.04 m off the road, measured where each stands. On an M2 with 8 GB the drive takes 15.7 ms a frame at 1280 by 720, 27 ms or less in 99 of 100 frames, with 1,480 draws and 2.7 million triangles.

## Limits

- Ground is one height for each spot: no overhangs, caves or walls. Cliffs get a scan from the side and keep the steps of the grid.
- A road cut into a slope shows the grid's cells beside it at 4 m. Take 2 m where people walk.
- Which kind of plant stands where is a guess from height, tone and the distance to the sea. A laser does not tell knee-high plants from the ground, so `fill` guesses those from how green it is.
- `bridge.py` makes open spandrel arches of concrete, whole ones and halves in a row, and decks on beams. A truss or a hung bridge needs another one. What `crossings.py` reckons stands in the `about` of each plan: which span is the long one, the depth of beams, columns, the pattern of a railing.
- The sea has no tides, spray or surf that runs up a beach. For a beach take `shore/`.

## A road sampled across its width

A survey can describe a long corridor by a line and measured cross sections. `profile.py` makes one file per section for [the small reader](../../addons/anka_world/landscape/README.md). It keeps the road deck separate from the land passing below a bridge or above a tunnel. It supplies no meshes, junction graph or driving rules. For lane navigation, crossings or full terrain with separate height levels, use streets and onward.

```sh
python3 -m tools.landscape.profile pack SURVEY OUT
python3 -m tools.landscape.profile locate OUT LONGITUDE LATITUDE
```

The converter needs NumPy and Shapely from the existing toolchain. It uses the same ellipsoid as `tools.streets.town.Plane`, NumPy for typed data, and zlib as used by the height reader. Godot's built-in packed arrays take the columns directly. A grid of elevations cannot also describe a road above the grid. A vector tile lacks the measured lateral samples and a stable station across adjacent tiles. This small format retains both and requires no additional browser library.

### Survey format

`SURVEY/index.json` is a version 1 object. It gives `distance_m` (the final station in metres), `offsets_m` and `segments` **in road order**. Each entry names a unique `id` (letters, digits, underscores or hyphens, starts with a letter or digit) and a `file` in the same folder. Optional `from_m`, `to_m`, `rows`, `buildings` (count) and `sha256` are checked against the input. Include source credits, licences, vertical datum and landmark references with the survey. Top-level metadata is carried through. Do not include signed URLs or private data.

Every segment gives `version` (1), its `id`, the same `offsets_m`, and at least two `rows`. **Repeat the last complete row of one segment as the first of the next.** Store each building just once. Offsets in metres increase strictly through zero, even at float32 precision, positive right when looking along increasing station. The arrays below use that same order.

| Row field | Meaning |
| --- | --- |
| 0 | Station in metres of horizontal travel along the mapped line. Strictly increasing within each file |
| 1–2 | WGS84 longitude, latitude in decimal degrees |
| 3–4 | Road elevation in metres, then clockwise heading from true north in degrees |
| 5 | Flags byte. Masks 1, 2 and 4 mark bridge, tunnel and divided carriageway. Masks 8, 16 and 32 mark mapped lanes, width and shoulder |
| 6–8 | Heights in metres, colours as integer sRGB 0xRRGGBB, land cover as a string of one ASCII code per offset. The place defines its codes |
| 9–11 | Through lane count, width across through lanes in metres, width of one shoulder in metres |
| 12 | Signed shore offset in metres, or null when none is recorded |

The optional `buildings` array holds rectangles `[longitude, latitude, length_m, width_m, bearing_deg, height_m]` centred on those coordinates. Use one vertical datum throughout the survey. Widths and heights describe the observed world and its estimates. Record the difference in the survey's notes.

### Coordinate frames and search

The converter accumulates successive local east and south displacements in double precision. Each base is a multiple of 192 metres. Positions are rounded to 1/1024 metre within that frame. Whole-metre shifts preserve the shared point exactly. Split before local coordinates reach 16,384 m or an uncompressed section reaches 8 MiB. This is a local approximation along a path. It will not close a large geographical loop exactly.

`locate(folder, lon, lat)` returns the closest span of the packed survey. It checks interiors as well as vertices, both sides and both ends. It reports `id`, lower `row`, interpolation fraction `t`, `distance_m`, signed `offset_m` and unsigned `separation_m`. The projected centre is `road_x, road_y, road_z`. The requested point has local `x, z` and accumulated `global_x, global_z`. An exact tie keeps the earlier station. This projects into a local tangent plane for matching nearby entrances. A planar lookup cannot tell which level to take at a stacked junction.

The output index lists each section's filename, hash, byte count, bounds (west, south, east, north), `base_x`, `base_z`, counts and station range. Fetch by filename to reuse unchanged data. Its digest identifies the bytes, without authenticating the sender. Repacking leaves old content-addressed sections alone and replaces the index after the new sections are available. Keep the source survey and its rights record with the consumer.

### Optional ground beside a road

```sh
python3 -m tools.landscape.profile_land OUT --sea-level 0.0 --ocean O
```

This reads the packed survey, writes one `.land` file per section and updates `index.json`. Ship the new index and both filenames from every entry. The existing profile reader works by itself. Load the companion from `entry.land` for [the scenery builder](../../addons/anka_world/landscape/README.md#building-the-surroundings). Pass the local ocean code and mean level in the survey's own datum. Without any such samples a section has no water mask.

Only ocean observations within the section's bed frame contribute to it. A signed shore measurement may fall between the terrain samples. At that crossing, the bilinear filter keeps the nearby cells at least 0.15 m below still water, leaving deeper measurements intact. This guides the surf. The shore marker adds neither land nor navigable depth.

Connecting matching columns across every pair of rows turns the hillside inside out at the first hairpin. The converter projects observations into a common east/south frame and triangulates them there with SciPy's Qhull. This uses the existing toolchain and leaves the browser only the chosen samples and their connections. A height grid at the same spacing would cover empty country as densely as the road. Godot's own Delaunay algorithm would have to be run afresh while driving. The bed for the shared sea shader uses a 16 m grid and a distance transform, only for the colour and height of the waves. Surface triangles still determine where land meets water.

Near the road, sample density follows the survey. It falls away to one row per 180 m at 1.5 km. Profiles and both adjacent ends are considered together. The terrain is pinned just below the shoulder, with a short taper into surveyed ground. A bridge flag applies from that station to the following one. The land beneath that span retains its measured height. Both ends of an approach have clearance below the deck. A 60 m cosine taper across abrupt category changes and a 1 in 5 limit on verge movement keep the pavement within the radius of the bend. These transitions estimate what the map does not describe. The original dimensions remain in the profile.

For a rocky headland, gully or riverbed, add a denser survey just there. In Python call `profile_land.prepare(folder, infill=measure)`. The compiler calls `measure(section)` with one unpacked profile at a time. Use its stable `id` and return `None` where the ordinary cross sections suffice. Otherwise supply one row per additional reading in the following order.

| X | Y | Z | RGB | Cover |
|---|---|---|---|---|
| Local metres east | Elevation in the road's vertical datum | Local metres south | sRGB integer such as `0x94857b` | Printable ASCII code such as `ord("R")` |

Coordinates are local to the section as in `section["points"]`. Return a numeric array or list of rows. Reserve `X` for the artificial road edge. The compiler measures distance to the nearest centreline station and rejects observations farther than the widest survey offset or nearest a non-adjacent section. A shared spatial index on the road stations is built only for this option. Select the closest section when preparing the data. An empty list adds nothing.

Fit all readings to the same vertical datum before packing. Existing cross sections and the pinned verge take precedence at duplicate positions. On an approach the compiler discards returns inside the shoulder and up to 1.6 m beyond it, then tapers toward the measured ground out to 6 m. Under a marked span supply bare earth only. A return from the bridge deck can fill the space beneath it. Check for overhead structures and sharp bends that bring distant sections together. The same mesh supplies shading, contact and planting. The road profile is unchanged and the runtime needs no extra file.

The extra file holds local differences in 1/32 m, RGB565 colours, cover bytes, normals, triangle indices, the tapered widths and, where needed, a half-float depth image. The 8 MiB uncompressed limit still applies. At most 65,535 vertices fit in a section. Build more, shorter sections for denser observations. A normal bend sees the same observations on both sides of a join. A marked bridge can cross another part of the same roadway. A road folding back across several **non-adjacent** sections or a tunnel through a mountain needs a separate local survey for all visible layers. A single triangle surface cannot represent them all. The generated bridge sides, tunnel shell and building boxes are envelopes. Use the bridge, gallery, fronts and house makers for individual structures.

Tests are `tests/profile_land.py` and `tests/anka_profile_land.gd`. They check the direction and area of every face in both example surveys, matched end rows, damage rejection, a deck and the bed under it, the ground at both edges of a turn and where a body can stand.

### Connecting adjacent lanes

After `profile_land`, run the last optional step for a drivable road.

```sh
python3 -m tools.landscape.profile_links OUT --reach 300
```

Add `--rails FILE` for a JSON list of measured guardrails. Each entry has an `id` and a `line` of at least two `[station_m, right_offset_m]` pairs. Stations increase along the centreline. The offset in metres is negative on the left, positive on the right. Split at changes of side or gaps in the observation. The tool interpolates the two ends of a rail at a section boundary. Supplying an empty list clears previous rails. The converter preserves existing rails when the option is omitted. A place owns the measurements, their supporting evidence and licence notices.

When a boundary cuts a rail, the catalogue marks the outgoing piece with `continues_after` and the next with `continues_before`. These optional flags refer to increasing station, including rails on the left. The two pieces keep the same height, heading and collision at the cut. Rebuild older catalogues with the original rail measurements to preserve continuous beams.

The catalogue gains a `stamp` for invalidating stale registrations and a `links` filename with its byte count and SHA-256. Each section's `at` gives its integer origin in metres east and south. `shift` is the previous origin minus this one, or zero for the first section. Add this translation to a carried position moving forward, subtract it when moving back. The section's `before` and `after` are start and count in records of the links file. The shared end station already belongs to both profiles. Each overlap supplies only the measured rows *beyond* the seam, in ascending order, within the requested length in metres. The closest row is always included if an adjacent section exists. At a true terminus the count is zero.

The file starts with AWJ1, the SHA-256 of all subsequent bytes, an unsigned little-endian 32-bit uncompressed length, then the deflated table. Every record is seven little-endian float32 numbers. They give local x, y, z, compass bearing in degrees, paved half-width excluding shoulder, lane count and signed distance from this seam. An 8 MiB limit bounds the raw table. Its size scales with the number of joins and overlap length, independently of the area of surveyed land. Bundle the catalogue and links with the application. The [road loader](../../addons/anka_world/onward/README.md#surveyed-road) can request the independent profile and terrain files as needed.

`tests/profile_drive.py` compares overlap rows to their source in four local frames, checks the sloping and water crossings, a guardrail clipped through the seam, damaged input and stable repeated output.
