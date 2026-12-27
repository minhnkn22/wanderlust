# The streets between Dewey Street and Berkeley Street

3.5 km of Santa Monica on real ground: Dewey Street, 23rd Street, Ocean Park Boulevard, 28th Street, Stewart Street, Nebraska Avenue, Berkeley Street, the way that a car can really take. `game/data/story/sm`, 13 MB in 399 sections, is
built from this folder. Zero is 34.0207775 N, 118.461037 W, x to the east, z to the south, y in metres over the datum of the survey (NAVD88). Bubuey's own frame lies at (-163.758, 47.68, -1182.714) in it.

| File | What it is |
| --- | --- |
| `map.osm`, `map.json` | OpenStreetMap of 27 December 2026, cut to 160 m of streets and 80 m of houses beside the way there and the way back (`tools/streets/ways.py`, `strip.py`). The route is in `map.json` |
| `changes.json` | The names of the traces, streets moved and widths measured where they meet the square round the guest room, Berkeley Street moved to where the photograph has it, the two buildings that Bubuey's draws itself taken out, and its yard flush with the street |
| `dewey.npz` | The bend of Dewey Street from its laser survey, 1 m, for the ground of the town round it. The square itself is a hole in the town: `sm_dewey_block.gd` draws it |
| `ground.json`, `heights.npz` | Bare ground every 8 m from the USGS seamless model at 10 m, level under Bubuey's. The 2 m survey of 2016 counts some halls as ground |
| `trace.py`, `traced.json` | 23rd Street, Ocean Park Boulevard, 28th Street, Stewart Street and Nebraska Avenue as read off two aerial photographs: kerbs, islands, verges, every painted line, arrow, word and crossing, in metres along a line. The numbers are in `trace.py`, whose head says how fine they are |
| `rules.json` | They drive on the right, and all ground of a section is one sheet |

```sh
cd places/bixby/atum          # or a checkout of Atum World, with npm ci --prefix tools/streets once
python3 tools/measuring/ground.py ../sources/streets/sm/ground.json ../sources/streets/sm/heights.npz      # only if the plan changed
python3 -m tools.streets.build ../sources/streets/sm ../game/data/story/sm ../sources/streets/sm/rules.json ../sources/streets/sm/changes.json     # three minutes
python3 -m tools.streets.coloured ../game/data/story/sm PHOTOS --pixels 128 --known road=0.12 pavement=0.33 kerb=0.33 path=0.3      # PHOTOS: NAIP 2022, one I_J.webp for each section
python3 -m tools.streets.cracks ../game/data/story/sm_streets/cracks.png
```

**Measured:** where streets and houses are (the map), the height of 1,027 of 1,053 houses (the map, which has them from Los Angeles County), the ground, the five traced streets, and the width of Berkeley Street and of the streets that touch the guest room's square. **Guessed:** the widths of all other side streets, by their kind; how light asphalt (0.12) and concrete (0.33) are in daylight. **Invented:** where a crack, a sealed seam or a patch lies. **Left out:** lowered kerbs before driveways. **Not there yet:**
house fronts, trees, wires, signals, parked cars, traffic. The I-10 freeway crosses Stewart Street on a bridge (10/LA/53-1600,
`way/30607283` and `30607326`), which the street tools leave out: today both carriageways end in the air at either side of the street. That bridge is the next thing to build here.

`game/story/places/sm_streets.gd` draws the ground with the engine's `streets/sheet.gd`. It is an entry in `extras` of the scene `sm` in `game/data/journey.json`, so the story's own script needs no line for it. `tests/streets_views.gd` takes pictures every 250 m from the
driver's seat and from above.
