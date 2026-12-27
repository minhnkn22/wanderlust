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
| `style.json` | what this region's houses are like, and their colours | looked at in photographs, none kept | ours |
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
- **I** Cars park along both kerbs of Bush Street (the hotel's own picture of its front shows them), so three lanes of
  3.36 m are driven on. Bush Street is one way to the east, as the map says.
- **I** The other streets keep the widths the street tool derives from their class and lanes: Mason, Powell, Pine and
  Sutter are not yet measured against the laser.
- **V** Nothing in this folder.

- **M** Street trees: where each of 244 stands, its kind and its trunk (DataSF). **I**: their size and habit: `plants.json`
  has a laurel fig, a London plane and one small evergreen that stands for the 126 others. Each has a pit of soil.
- **I** Steel lamps on masts with an arm over Bush Street. **V**: where they stand (36 m apart, in turn on both sides).
- **V** 71 parked cars along both kerbs of Bush Street, all looking east as the street runs, none before the hotel's
  door: `dress.py`. The models are the game's own (`game/assets/cars`, credits there).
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
python3 $S/row.py ATUM_WITH_ROW $S game/data/story/sf_bush game/data/story/sf_bush     # needs tools/houses/row.py (feat/bush)
python3 $S/dress.py $A $S game/data/story/sf_bush                                      # trees' rows, pits, lamps, parked cars
python3 $S/plants.py $A LEAVES game/assets/story/sf_bush/plants                        # the three kinds of tree, a minute; LEAVES as at Bubuey's
```

Result: 68 streets, 153 lanes, 182 turns, 228 buildings, 168,524 triangles, 5.9 MB; the row 43 fronts, 97,576
triangles, 1.1 MB gzipped (`row.glb.gz.bin` with its palettes in `row.png`); pits and lamps 28 KB (`dress.glb.gz.bin`),
244 trees, 11 lamps and 71 cars in `dress.json`; the trees 2.1 MB. `story/places/sf_golden_gate.gd` unpacks and draws
all of it, set back by its own mount so that it lies in the town's metres wherever the story puts the scene.
