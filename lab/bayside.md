# San Francisco • West from the Wharf

Start at `?bayside=wharf&hour=13`. For a shorter session `?bayside=drive&hour=16` starts at the car near Ghirardelli Square. The real district has a complex mix of pedestrian, industrial and transit areas. This outing simplifies those boundaries. The [source ledger](../DATA.md#san-francisco-western-waterfront) distinguishes the mapped positions from the playable ones.

## Reuse

The [place recipe](../src/builder/wharfWalk.js) registers a second outing on the existing SF pier. It has its own parking, menu, walking stops and route costs. The general pier code owns service, state, orders, seating and local navigation. [shoreTrail](../src/shoreTrail.js) joins a sequence of approach points to the deck in either direction. It shares the planter locations with collision and the angular motion with the camera. Multiple half-turns accumulate in simulation state. Each new district still needs surveyed waypoints, access checks and its own facades.

This was an extension to existing Three.js batches and the pier kit. The existing graph already encodes directional streets. Scoring a preferred corridor preserves those edges and avoids introducing a second router or a dependency on a map service. Existing characters use the same animation and meshoptimizer detail levels as the counters on Pier 39. The short reversible turntable uses the attraction camera and bell. No new model package, engine or paid asset is required. Clock tower, shop signs, kites and the steel arch are hand-built. The factory shell casts a shadow without rendering every window trim piece into the shadow map. The fountain court streams separately within 115 m.

## Reproduction

- `node lab/cityPier.mjs` moves and reorders the San Francisco layout. It checks the corridor both ways, both tills, bench, planter and turntable access, repeated reversals, invalid data and the existing piers.
- `SHORE=1 node lab/pierTrip.mjs` exercises Travel, the walk to Pier 39 and back, buying a crab cocktail, turning the car, buying a sundae, sitting, walking back to the vehicle and driving through the marina and Crissy Field to Fort Point. It advances the real simulation in fixed steps with rendering suppressed and rejects forced recovery.
- `node lab/benchmarks/capture.mjs sfCrab sfHyde sfSquare sfBasin sfField sfArch` uses six fixed views. `npm run lab:gallery` builds the slider comparisons. `npm run lab:bayside` produces just the six local comparisons without changing statewide coverage. The licensed photographs are visual references from different viewpoints.

| Camera | Draw calls before → after | Triangles before → after |
| --- | ---: | ---: |
| sfCrab | 212 → 261 | 738,013 → 768,914 |
| sfHyde | 205 → 239 | 554,025 → 658,714 |
| sfSquare | 216 → 298 | 628,052 → 794,515 |
| sfBasin | 90 → 111 | 367,078 → 424,674 |
| sfField | 95 → 119 | 389,051 → 414,621 |
| sfArch | 84 → 89 | 373,412 → 393,964 |

The offline HTML changed from 72,622,186 to 72,868,360 bytes including notices, an increase of 246,174 bytes. These are full scene counters from a deterministic lab run. They include other actors and shadows. No laptop frame rate is inferred. The main remaining performance risk is the busy square. Additional high-detail interiors, exact surveyed facades, a full cable car line and real-time marina traffic are outside this study.
