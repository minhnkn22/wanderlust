# Mapped streets beyond the first corner

The [block survey](../src/data/blockNetwork.json) connects 60 of the short [town street arms](townStreets.md) to 17.12 km of additional streets in five districts. Each of the ten separate networks has at least two ways back onto the main route. The bake keeps through routes, including around corners, and omits isolated streets and dead ends. The graph describes a selection from each district.

| District | Center station in m | Highway arms | Nodes | Segments | Added metres | Networks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Oxnard | 75,254 | 3 | 12 | 13 | 906 | 1 |
| Lompoc | 220,813 | 21 | 53 | 59 | 7,047 | 2 |
| Guadalupe | 270,693 | 7 | 21 | 23 | 2,575 | 2 |
| Pismo Beach | 296,362 | 15 | 37 | 36 | 2,649 | 2 |
| Santa Cruz | 600,435 | 14 | 42 | 42 | 3,946 | 3 |
| Total | | 60 | 165 | 173 | 17,123 | 10 |

These counts exclude highway pavement and the existing first arms. The new links alone support 18 independent loops by the graph cycle rank, computed as segments minus nodes plus networks. Including the highway as a connected path yields 68 independent loops. A loop can span several blocks. Some portions share the same streets.

## Where the geometry comes from

The derivative uses 15 [OpenFreeMap](https://openfreemap.org/) vector tiles at zoom 14 from edition `20261122_124456_pt`, © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [OpenMapTiles](https://openmaptiles.org/), under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The tile URL template lives in [get.py](../geodata/get.py). The compact graph is about 29 kB, about 5.6 kB compressed. Playing requires no tile requests.

1. [blockNetwork.py](../geodata/blockNetwork.py) reads the district centers and half length from [townLots.json](../geodata/townLots.json). The source window extends 750 station metres either way from the center and out to 340 m on both sides. It uses the same geographic registration and local metric projection as the [footprint survey](townBlocks.md). The game station stays in the original alignment frame.
2. Clip roads to their source tiles to eliminate buffered duplicates. Keep minor through trunk roads with no marked ramps, expressways, grade separation or private access. Exclude mapped ocean, river and lake surfaces with an 8 m buffer. Split centerlines at crossings before simplifying bends to a 2.1 m tolerance. Match street names geometrically to road labels. Drop unlabeled lines.
3. Match roads arriving at the highway by their lateral displacement, depth and direction against each active arm. The bake reads the unmodified street survey and mirrors the runtime service and lookout exclusions to avoid feeding its own adjustments into the next run. Each attachment matches an actual game arm endpoint to within 1 cm. Lompoc's West Ocean Avenue and South H Street both keep their original 80 m approaches.
4. Merge nearby points within 19 m to close split carriageways and tile seams, preserving arm endpoints. This proximity rule can join two sections without an explicit shared source vertex, so the resulting junction is inferred. Remove links coming within 20 m of the highway centerline and acute folded returns. Prune hanging branches and components with fewer than two arm connections. Check the final simplified pavement against mapped water again.

The graph is undirected. One-way regulations, turn rules, exact widths, elevations, signal locations and traffic operations need separate evidence. Widths use the street class estimates in the original survey. Tile resolution, missed bridge tags, matching to a parallel road and the merger of nearby split carriageways can alter real topology. This game data should never guide real driving.

## Contract and checks

Version 1 nodes contain local ID, X and Z in world metres and nearest highway station `s`. Positive X points east and Z south. A tie to the original survey has a `crossing` ID and zero-based `arm` number. Only three such ties specify a shorter runtime approach `length`, all on arm 0. Guadalupe's cross-270221 uses 56.88 m, Pismo Beach's cross-296559 uses 70.50 m and Oxnard's cross-75578 uses 28.36 m. The original highway and street survey stay unchanged. Each straight segment has an ID, endpoint IDs, road name and full width in metres. Node indices follow coordinate sort order within each district. Keep persistent references by crossing and arm, since changing a district can renumber its internal nodes.

For a new district, add a station and district ID to the footprint configuration, bake the upstream crossings and verify the corridor tie first. Run from the repository root with the [geodata dependencies](../geodata/requirements.txt) and Node supporting JSON import attributes.

```sh
(cd geodata && python blockNetwork.py --check)
node lab/blockSurvey.mjs
```

Omit `--check` to regenerate the JSON after a survey change. The test checks the packed geometry against every runtime highway arm, including unconnected ones. It detects crossing or overlapping roads without a common node, missing exits, dead ends and broken attachments. It repeats with translated and reordered inputs, then displaces an endpoint to verify failure. Check the maps and drive the changed service approaches before accepting new data.
