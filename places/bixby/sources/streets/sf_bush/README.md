# Bush Street, San Francisco: the 700 block and one block round it

The end of the trip: the town of `res://data/story/sf_bush`, in which the Golden Gate Hotel
([../../venues/sf_golden_gate](../../venues/sf_golden_gate/README.md)) stands at 775 Bush Street.

Frame: origin 37.79025 N, 122.4098 W (the middle of the box 37.7883, -122.4122 to 37.7922, -122.4074), x east, z south,
y metres above NAVD88. Bush Street runs 9.09° north of east here: its middle line is z = -0.16·x + d, see `street.json`.

## What is here, and where it is from

| File | What | Source | Licence |
|---|---|---|---|
| `map.osm`, `map.json` | streets, crossings, building outlines, 504 ways | OpenStreetMap through Overpass, 27 December 2026 | ODbL 1.0, © OpenStreetMap contributors |
| `heights.npz` | the ground every 2 m (217 × 212), buildings and cars taken out, smoothed over 1 m | USGS 3DEP laser survey CA_SanFrancisco_1_B23, read as points (EPT) by `laser.py`, gridded by `ground.py` | public domain (USGS) |
| `street.json` | the laser's height every 5 m along the middle of Bush Street, and the street's line | the same | public domain |
| `buildings.json` | 197 buildings: id, ground, roof, height, peak and outline only | DataSF "Building Footprints" ynuv-fyni | PDDL 1.0 |
| `trees.json` | 252 street trees: id, position, kind, trunk, plot, site. No addresses, no carers | DataSF "Street Tree List" tkzw-k3nq | PDDL 1.0 |
| `changes.json` | what is corrected in the map before building; `outlines` are written by `outlines.py` | measured here, see below | ours; outlines PDDL |
| `plants.json` | three kinds of street tree for Atum World's `tools/planting` | leaves: ambientCG LeafSet010, LeafSet022, LeafSet024; bark: Poly Haven bark_platanus | CC0 1.0 |
| `style.json` | what this region's houses are like, their colours, what their walls are rendered with, which seven one walks up to (`near`), and what was seen of four neighbours of the hotel (`fixed`) | looked at in photographs, none kept | ours |
| `scans/polyhaven.json`, `scans.py` | four scanned surfaces at 1k, fetched by Atum World's `tools/polyhaven.py restore` and laid out for the game by `scans.py` (852 KB in `game/assets/story/sf_bush/scans`): White Stucco 02 (Rob Tuytel), Concrete Floor Worn 001 (Dimitrios Savva, Rico Cilliers), Asphalt 04 (Jenelle van Heerden, Sergej Majboroda), Walnut Veneer (Jenelle van Heerden) | polyhaven.com, pages and checksums in the file | CC0 1.0 |
| `rules.json` | traffic drives on the right | | |

Nothing here names or describes a resident. Photographs were looked at and measured, none is in Git.

## Measured (M), inferred (I), invented (V)

- **M** The fall of Bush Street: 6.7 m over the 145 m from Mason Street (x = -58) to Powell Street (x = 87), and 10.6 m
  over the 260 m of `street.json`, which begins 72 m west of Mason and ends 43 m east of Powell. The built lanes lie
  within 0.18 m of the laser everywhere (asked for: 0.3 m).
- **M** Bush Street between kerbs: 15.0 m on four cross-sections of the laser (7.4 m north and 7.6 m south of the map's
  line), pavements 3.1 m, house fronts 21.2 m apart, kerbs 0.08 to 0.12 m high. Hence `width` and `sidewalk:both:width`
  in `changes.json`.
- **M** The pavement before the hotel: 49.69 m at its west end, 49.33 m at its east end. Its front wall stands 10.75 to
  10.9 m south of the street's line.
- **M** Outlines and heights of buildings: `outlines.py` gives 178 of the map's houses the city's outline and height,
  because the map draws this block as plain rectangles some 1.2 m beside where the houses stand (the hotel's east
  neighbour reached 1.3 m into its lobby). 226 of 228 have a known height. What hangs over the pavement in the city's
  outlines (cornices, bays) is cut back to the building line that the laser shows, and 0.32 m more for the fronts.
- **I** The fronts of Bush Street from x = -175 to 175: `row.py` has Atum World's `tools/houses/row.py` draw one for each
  of the town's 43 fronts there, by `style.json`: storeys from the measured height, bays, shops, garages and fire
  escapes by a seed. **Which house has what is invented**; no front is copied from a photograph.
- **I** What four houses beside the hotel are like (`fixed` in `style.json`), from the hotel's own picture of its front,
  looked at once: a low white shop with an awning to the east, a low black front to the west, a grey house of flats and
  a red brick one with fire escapes beyond them. Their window counts and every detail are still the seed's.
- **I** Walls: stucco on four fronts in seven, lapped boards on two, smooth render on one; red paint is brick.
  Rain marks under every ledge and splash at the foot, by how far each point of a wall lies from both.
- **I** San Francisco's pavements are concrete scored into squares of about 0.9 m, with driveways across them at
  garages, red kerbs at corners and hydrants, white before a hotel's door, yellow at loading bays; parking meters
  along the kerb, round iron covers in the road, cable-car rails with their slot in Powell Street.
  **V** where each cover, lid, meter, sign, hydrant and mended strip lies: `dress.py` puts them by seed.
- **I** Cars park along both kerbs of Bush Street (the hotel's own picture of its front shows them), so three lanes of
  3.36 m are driven on. Bush Street is one way to the east, as the map says.
- **I** The other streets keep the widths the street tool derives from their class and lanes: Mason, Powell, Pine and
  Sutter are not yet measured against the laser.
- **V** Nothing in this folder.

- **M** Street trees: where each of 244 stands, its kind and its trunk (DataSF). **I**: their size and habit: `plants.json`
  has a laurel fig, a London plane and one small evergreen that stands for the 126 others. Each has a pit of soil.
- **I** Steel lamps on masts with an arm over Bush Street. **V**: where they stand (36 m apart, in turn on both sides).
- **V** 57 parked cars along both kerbs of Bush Street, all looking east as the street runs, none before the hotel's
  door or a driveway: `dress.py`. The models are the game's own (`game/assets/cars`, credits there). Two are left out
  here, the old bus and the saloon: their bodies carry their makers' emblems, which show from a pavement.
- **M** The lot of 775 is a hole in the town's ground (`holes` in `changes.json`): the hotel's floor is level where the
  pavement falls by 0.36 m.

Left out: way/256733822, the hotel itself, which is a place of its own; way/417099350 and way/877453184, which lie on
another level (the tool says so). Nine alleys are reported as "tight" and built as narrow as they are.

## Build

```sh
A=~/anka-world        # Atum World at the commit of ../../../atum.lock.json
S=$PWD/sources/streets/sf_bush
(cd $A && python3 -m tools.streets.fetch 37.7883,-122.4122,37.7922,-122.4074 $S)      # only to renew the map
W=~/Wanderlust-native/work/bush/laser
python3 $S/laser.py $A $W                                                             # 213 MB of points into W, once
python3 $S/ground.py $W/laser.npz $S                                                  # heights.npz, street.json
python3 $S/outlines.py $S                                                              # the city's outlines into changes.json
(cd $A && python3 -m tools.streets.build $S $PWD/game/data/story/sf_bush $S/rules.json $S/changes.json)
python3 $A/tools/polyhaven.py restore $S/scans && python3 $S/scans.py $S game/assets/story/sf_bush/scans                  # the four scans, 9 MB fetched once, kept out of Git
python3 $S/row.py ATUM_WITH_ROW $S game/data/story/sf_bush game/data/story/sf_bush     # needs tools/houses/row.py (feat/bush)
python3 $S/dress.py $A $S game/data/story/sf_bush                                      # trees' rows, pits, lamps, parked cars
python3 $S/plants.py $A LEAVES game/assets/story/sf_bush/plants                        # the three kinds of tree, a minute; LEAVES as at Bubuey's
```

Result: 68 streets, 153 lanes, 182 turns, 228 buildings, 168,466 triangles, 5.9 MB; the row 43 fronts, 115,001
triangles in three surfaces (paint, glass, and everything of one plain colour), 1.2 MB gzipped (`row.glb.gz.bin` with
its palettes in `row.png`); kerb paint, covers, driveways, meters, hydrants, rails, pits and lamps 8,388 triangles,
107 KB (`dress.glb.gz.bin`), 244 trees, 11 lamps and 57 cars in `dress.json`; the trees 2.1 MB; the scans 852 KB.

**What the streets are made of** is `game/story/places/sf_bush_looks.gd`: whoever owns the town node sets
`town.materials = load("res://story/places/sf_bush_looks.gd").materials()` before `town.open()`, and `town.reach` to its
`REACH` (200 m: Bush Street from end to end, not the blocks behind; the town is two thirds of all draws at low sun).
With Atum World `feat/bush` the pavement is scored squares; with the engine as pinned it is the plain scan. `story/places/sf_golden_gate.gd` unpacks and draws
all of it, set back by its own mount so that it lies in the town's metres wherever the story puts the scene.
