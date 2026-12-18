# City build-out · Santa Monica and San Francisco

Written 18 December 2026. This note answers whether the two cities are being built out, records what the repository already holds for each, and describes the first increment for each. Coordinates are district metres (X, Z) from `src/builder/districts/<id>.json`.

**Limit that shaped this work.** The workspace reached GitHub and package registries only. Map tile, elevation and photo hosts were blocked. No new OpenStreetMap data, elevation or reference imagery was fetched. Everything below uses inputs already in the repository. Nothing was compared against a photograph.

## Audit

### What is playable now

| | Santa Monica (`sm`) | San Francisco (`sf`) |
| --- | --- | --- |
| Extent of the district | 4.9 × 6.1 km, [-810, -2070] to [4120, 3980]. Ocean Avenue to Venice and inland past Berkeley Street | 3.8 × 6.5 km, [-1420, -925] to [2390, 5620]. Fisherman's Wharf to Fort Point and south to Sutter Street |
| Drive and walk anywhere on mapped streets | Yes. Generated asphalt, kerbs, sidewalks, crosswalk paint, houses, fences, trees and parked cars across the whole extent | Yes. Generated asphalt, sidewalks and extruded buildings across the whole extent, on elevation where the relief grid covers it |
| Places you can enter | Dune Café, Breakwater Surf, Mariner Hotel, Ocean Arcade (three shops), Dewey Street guest room, Bubuey's | Fog Bell Coffee, Portside Hotel, Tideline Surf, Golden Gate Hotel at 775 Bush Street |
| Bespoke places | Pier and Pacific Park, California Incline, beach, bikeway | Pier 39, wharf, Coit Tower lookout, bridge and Fort Point finish |
| Streets with a detailed kit | Signalled crossings with network traffic: four before this work | Terraced frontage with kerb, parking lane, street trees and parked cars: 42 m beside the hotel before this work |
| Elevation | None. The district is flat except the Incline bluff | Terrarium grid, 32 m spacing, covering X 160–2400 and Z -960–2496 |

So both cities already exist end to end as generated streets and buildings. What was thin is the layer between that generic city and the few bespoke venues: the detailed street treatment stopped a few metres from each showpiece.

### Geographic inputs already in the repository

| Input | Santa Monica | San Francisco | File |
| --- | --- | --- | --- |
| Road centrelines with class, layer and inferred width | 14,750 lines; 361 km at 7 m or wider, 940 km narrower (paths, sidewalks, service) | 11,521 lines; 272 km and 461 km | `src/data/<id>.json` → `roads` |
| Street names | 295 | 302 | `labels` |
| Building footprints with mapped or estimated height | 33,228 | 17,518 | `blocks` |
| Land cover, water, sand, piers | Yes | Yes | same file |
| Source tiles for a reproducible re-extract | 25 cached z14 tiles | 15 cached z14 tiles | `geodata/*.pbf`, `geodata/extract.py` |
| Elevation | Not baked for the district | 71 × 109 samples in the pack; `geodata/districtRelief.py` | `relief` in the pack |
| Stops and landmarks | 5 lots, 3 mall shops, 11 landmarks, 6 locals with schedules | 4 lots, 10 landmarks | district pack |

Not in the repository for either city: traffic signal locations, lane counts, one-way restrictions beyond what the extract carries, kerb lines, parking rules, driveways other than mapped service roads, street trees, building use, storefronts, façade materials, and any street-level photograph.

### What the shared builder already generates from data

- **Lots** (`lots`): café, hotel and surf rooms from `catalog.json`, with entrance, counter, seats, parking and saved visits.
- **Main street** (`street`): sidewalk sections, driveways, crossing, patio and kerb furniture on the district's principal street.
- **Mall row** (`mall`), **bikeway** (`bikeway`), **inland street trees** (`streetTrees`), **metered kerb** (`parking`), **locals** (`locals`).
- **Signalled crossings and network traffic** (`avenues`): any near-right-angle four-way, 6–24 m wide, on flat ground with right-hand traffic.
- **Terraced frontage** (`terrace` on a lot): kerb, parking lane, bays, street trees, parked cars and apartment or shop fronts on a graded street. Before this work it existed only as part of a hotel lot and only facing −X.
- **Relief** (`relief`): street surface, levelled junctions and level pads under lots.

## Increment · San Francisco

**What was added.** Eleven `streetRuns` in `src/builder/districts/sf.json`. Bush Street now carries the hotel's street treatment on both sides for two whole blocks: the 700 block from Powell to Mason, including the frontage opposite the hotel, and the 800 block from Mason to Taylor. That is 454 m of new kerb and frontage beside the 42 m that existed.

| Run | Centre Z | Half length | Side | Fitted grade | Fronts |
| --- | ---: | ---: | --- | ---: | ---: |
| bush-700-a1, -b1 | -370 | 20 | hotel side, opposite | 4.7% | 5, 4 |
| bush-700-a2, -b2 | -330 | 20 | hotel side, opposite | 6.1% | 4, 4 |
| golden-gate (existing lot), bush-700w-b1 | -289 | 21 | hotel, opposite | 4.7% (authored) | 4, 4 |
| bush-800-a1, -b1 | -223 | 21 | both | 1.4% | 5, 5 |
| bush-800-a2, -b2 | -181 | 21 | both | 3.7% | 6, 5 |
| bush-800-a3, -b3 | -139 | 21 | both | 4.5% | 5, 6 |

**How it is built.** A street run is the existing terraced frontage recipe placed by data instead of by a hotel lot. `facing: -1` turns the same kit to face +X, which is how the opposite frontage is made. A run without a `grade` is fitted between the relief levels at its two ends, and an end that meets an earlier run or lot takes that level, so consecutive and facing runs form one street surface. `tools/streetRuns.mjs` derives the runs from `geodata/streetRuns.sf.json` and the map extract; rerun it with `--write` after a data refresh.

### Measured, inferred, invented

| Element | Status | Source |
| --- | --- | --- |
| Street position, cross streets, block lengths | Measured | OpenStreetMap centrelines and sidewalk lines in the extract |
| Building line on the opposite side (X 2072.1) | Measured | Mapped footprint faces lie at 2071.1–2072.8 |
| Width of each front along the street | Measured | Mapped footprint extents. A footprint wider than 11.5 m is drawn as equal repeated modules |
| Storeys | Inferred | Mapped or estimated footprint height, at 3.12 m a storey, clamped to 2–8 |
| Gap in run bush-700-b2 at Z ≈ -312 | Measured | A mapped service drive reaches the building line there. The generator leaves it open |
| Street level and grade of each run | Inferred | Terrarium samples averaged to 32 m, with the game's junction levelling. The hotel's 4.7% remains an estimate |
| Kerb offset, sidewalk and parking lane widths | Invented | Copied from the hotel lot's frame |
| Front type (all "apartments"), wall colours | Invented | Seeded choice from nine colours in the recipe |
| Street trees, parked cars, meters | Invented | Seeded placement |
| Parking on both sides, cars facing east | Invented | Not checked against the street |

### Not done, and why

- **No reference comparison.** PROJECT_STATE asked to compare the opposite frontage, block ends and crests to references. Reference imagery could not be fetched. The fronts are plausible stand-ins on measured footprints, not likenesses.
- **Cross streets.** The kit only supports streets that run along district Z. Powell, Mason and Taylor run along X, so the block ends are still the generic corners. Supporting them needs a rotated frame in the recipe.
- **Rear of the lots.** A kit building is 12 m deep. The mapped footprint it replaces is 16–42 m deep, so the back of each lot is empty when seen from above.
- **Driveway.** The kerb runs unbroken across the mapped drive. A dropped kerb is not part of the kit.
- **The 600 block and beyond.** Left out because of cost, below.

## Increment · Santa Monica

The district is already drivable and walkable everywhere, so "the next block or two" here means the detailed street layer around the opening, using the existing `avenues` recipe.

**What was added**, all in `src/builder/districts/sm.json` plus the rebaked `src/builder/lanes/sm.json`:

- Signalled crossing `rose`, Walgrove Avenue × Rose Avenue at (2422.4, 2900.8). It is 214 m south of the Dewey Street guest room.
- Signalled crossing `ocean-park`, 23rd Street × Ocean Park Boulevard at (2506.8, 1880.6). It is on the drive from the room to breakfast.
- Two traffic routes: Walgrove Avenue from Dewey Street south past Rose Avenue, and Rose Avenue either side of Walgrove. Network traffic now runs on the streets south of the room. The lane pack grew from 26 to 30 directed routes, 23,816 to 27,079 bytes.

Shareable starts: `/?avenue=rose` and `/?avenue=ocean-park`.

| Element | Status |
| --- | --- |
| Crossing positions, bearings, arm widths | Measured from the map extract. 23rd Street is mapped 9 m wide north of Ocean Park Boulevard and 12 m south; the pack uses 10 |
| That each crossing has a traffic signal | Assumed, not verified. The extract carries no signal data and the map host was blocked. Marked in each record's `evidence` field |
| Signal timing, equipment, the waiting pedestrian, traffic volumes | Invented, as for the four earlier crossings |

**Not done.** No elevation was added; Santa Monica stays flat. No new enterable place was added. The mapped junction of Dewey, 23rd, Walgrove and Airport Avenue beside the room is not a right-angle four-way and the recipe cannot signal it.

## Evidence

Run from the project root with Chromium available (`CHROMIUM_PATH` if it is not at `/usr/bin/chromium`).

```sh
node lab/streetRuns.mjs
node lab/builder.mjs
node lab/districtRelief.mjs
node lab/bakeLanes.mjs --check
node lab/avenues.mjs
node lab/cityBuildout.mjs
VIEWS=/tmp/city node lab/cityBuildout.mjs
```

- `lab/streetRuns.mjs`, no renderer. Compiles the pack; checks unique IDs and both facings; that the hotel's street, threshold and lobby heights are unchanged to 2 mm; that every run is level across the street to 2 cm between the building lines and has no step at its ends; that Bush Street falls continuously from the hotel to Powell; that a duplicate ID, bad facing, unsupported front, overlapping front, crowded bay, a run on the hotel, a run across Mason Street and a facing run with a contradicting grade are each rejected; that reversing the run order builds the same street; and a moved fixture with the opposite slope and no venue.
- `lab/cityBuildout.mjs`, in the browser, cameras and probes in `lab/cityBuildout.json`.
  - San Francisco on foot: steps up both kerbs from the roadway in the 700 and 800 blocks; is stopped by fronts on both sides and by a parked car on the opposite kerb; walks the sidewalk from Powell to the hotel door, a 5.0 m rise, and arrives at the hotel; walks the opposite sidewalk from Mason to Taylor.
  - Santa Monica: assisted drive from each new crossing start clears the junction (135 frames held at the Rose Avenue red, none at Ocean Park on that seed) with network traffic present; the player then stops, gets out and crosses Rose Avenue sidewalk to sidewalk on foot.
  - The untouched checkout fails the parked-car probe, as it should.
- Old locations: `BUSH=walk,auto node lab/north.mjs` (walk into the hotel; Autopilot parks, checks in, rests and leaves), `MORNING=1 node lab/north.mjs` (guest room to breakfast to highway, through the new Ocean Park signal), `APPROACH=1 node lab/north.mjs`, `node lab/opening.mjs`, `npm run lab:check`, `node check.mjs`, `npm run build`. Results are in the development log entry.
- Two checks fail on the untouched checkout and still fail, for reasons outside this change. `BUSH=street node lab/north.mjs` measures sole contact of 11.2 and 10.4 mm against its 9 mm limit (tires stay within 1 mm). `MORNING=1 node lab/north.mjs` completes the drive, breakfast, payment and return, then stops on a console error from a blocked external host.
- The added routes and signal shift the timing of that deterministic morning drive. Before: holds at Pier Avenue, Berkeley Street and 18th Street and one local recovery. After: one hold at Pier Avenue and no recovery. One seed each; neither is a general result.

### Fixed views, before and after

Chromium software WebGL at 1200 × 760. Counts include shadow passes and everything else in view, and move with streaming and traffic state. They are not frame rates. No frame rate was measured.

| View | Draw calls | Triangles |
| --- | ---: | ---: |
| [Bush, up from Powell](cityBuildout/sf-bush-up-after.webp) ([before](cityBuildout/sf-bush-up-before.webp)) | 300 → 424 | 1,802,603 → 2,637,297 |
| [Bush, down from Mason](cityBuildout/sf-bush-down-after.webp) ([before](cityBuildout/sf-bush-down-before.webp)) | 444 → 560 | 3,051,423 → 4,314,846 |
| [Opposite the hotel](cityBuildout/sf-bush-opposite-after.webp) ([before](cityBuildout/sf-bush-opposite-before.webp)) | 298 → 365 | 2,440,974 → 3,273,811 |
| [Powell corner](cityBuildout/sf-bush-powell-after.webp) ([before](cityBuildout/sf-bush-powell-before.webp)) | 296 → 440 | 1,647,160 → 2,673,790 |
| [800 block from Mason](cityBuildout/sf-bush-800-after.webp) ([before](cityBuildout/sf-bush-800-before.webp)) | 65 → 157 | 931,853 → 1,670,543 |
| [Block from above](cityBuildout/sf-bush-block-after.webp) ([before](cityBuildout/sf-bush-block-before.webp)) | 251 → 361 | 1,416,904 → 2,289,191 |
| [Rose Avenue approach](cityBuildout/sm-rose-approach-after.webp) ([before](cityBuildout/sm-rose-approach-before.webp)) | 293 → 330 | 1,326,184 → 1,387,892 |
| [Ocean Park approach](cityBuildout/sm-ocean-park-approach-after.webp) ([before](cityBuildout/sm-ocean-park-approach-before.webp)) | 183 → 204 | 1,092,778 → 1,123,916 |

**Cost is the main risk of the San Francisco increment.** Presented triangles in the Bush Street views rose by 34% to 79%. A run's buildings are about 20,000–30,000 triangles of geometry and each parked car about 14,500. The generator therefore places at most one parked car a run, and a run's cars are drawn only within 165 m of the player (95 m in economy mode) while staying solid. The buildings have no reduced form. Check Bush Street on a real integrated GPU before adding more blocks; if it is too slow, the fix belongs in the frontage kit (a reduced far mesh), not in the data.

## Reuse and remaining hand work

- Reused: the terraced frontage kit, hill paving, district relief, street contact, parked cars and trees, the avenues recipe, lane baker, signal and crossing simulation. No new look, material or model.
- Shared code changed: `src/builder/compile.js` (validates `streetRuns`), `src/districtGrade.js` (runs, fitted grades, facing), `src/hillPaving.js` and `src/terraceFront.js` (facing), `src/district.js` (uses the plan's terraces).
- Hand-authored: the six block intervals and two building lines in `geodata/streetRuns.sf.json`; two crossing records and two route endpoints in the Santa Monica pack.

## Add another street

1. The district needs `relief`. The street must run along district Z.
2. Add the street's axis X, each side's building line and kerb offset, and the block intervals to a recipe like `geodata/streetRuns.sf.json`. Read the intervals from the sidewalk lines and footprint ends in the extract.
3. `node tools/streetRuns.mjs <district> <recipe> --write`, then `node lab/streetRuns.mjs` and `node lab/builder.mjs`. The compiler rejects a front on a lot, on another run or across a mapped road at least 4 m wide, and facing runs that disagree on the street level.
4. Add walk probes and views for the new blocks to `lab/cityBuildout.json` and run it.
