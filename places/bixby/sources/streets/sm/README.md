# The streets between Dewey Street and Berkeley Street

3.5 km of Santa Monica on real ground: Dewey Street, 23rd Street, Ocean Park Boulevard, 28th Street, Stewart Street, Nebraska Avenue, Berkeley Street, the way that a car can really take. `game/data/story/sm`, 13 MB in 399 sections, is
built from this folder. Zero is 34.0207775 N, 118.461037 W, x to the east, z to the south, y in metres over the datum of the survey (NAVD88). Bubuey's own frame lies at (-163.758, 47.68, -1182.714) in it.

| File | What it is |
| --- | --- |
| `map.osm`, `map.json` | OpenStreetMap of 27 December 2026, cut to 160 m of streets and 80 m of houses beside the way there and the way back (`tools/streets/ways.py`, `strip.py`). The route is in `map.json` |
| `changes.json` | Berkeley Street moved to where the photograph has it, the two buildings that Bubuey's draws itself taken out, and its yard flush with the street |
| `dewey.npz` | The bend of Dewey Street from its laser survey, 1 m, for the ground of the town round it. The square itself is a hole in the town: `sm_dewey_block.gd` draws it |
| `ground.json`, `heights.npz` | Bare ground every 8 m from the USGS seamless model at 10 m, level under Bubuey's. The 2 m survey of 2016 counts some halls as ground |
| `rules.json` | They drive on the right |

```sh
cd places/bixby/atum          # or a checkout of Atum World, with npm ci --prefix tools/streets once
python3 tools/measuring/ground.py ../sources/streets/sm/ground.json ../sources/streets/sm/heights.npz      # only if the plan changed
python3 -m tools.streets.build ../sources/streets/sm ../game/data/story/sm ../sources/streets/sm/rules.json ../sources/streets/sm/changes.json     # half a minute
```

**Measured:** where streets and houses are (the map), the height of 1,027 of 1,053 houses (the map, which has them from Los Angeles County), the ground. **Guessed:** the widths of all streets but Berkeley Street, by their kind. **Not there yet:**
house fronts, trees, wires, signals, parked cars, traffic. The I-10 freeway crosses Stewart Street on a bridge (10/LA/53-1600,
`way/30607283` and `30607326`), which the street tools leave out: today both carriageways end in the air at either side of the street. That bridge is the next thing to build here.
