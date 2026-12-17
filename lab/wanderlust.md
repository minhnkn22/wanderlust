# Wanderlust · From the guest room to Highway 1

Open the game at the root URL and press **G**. **M** enables sound. For manual exploration, walk out to the Model Y and press **F** near the driver's door. **0** opens the roadbook.

[Guest room](wanderlust/guest.png) · [Bubuey's frontage](wanderlust/front.png) · [Table service](wanderlust/breakfast.png)

The expanded Santa Monica extract spans 25 zoom-14 tiles. The game uses the local road network to connect the rental on Dewey Street, the Berkeley Street café and the coastal drive. Coverage and detail vary by block. Building footprints, approximate addresses and street geometry come from map data. The guest room, street elevations, furnishings, parking and entrance adjustments are artistic interpretations. See [sources and rebuild instructions](../DATA.md).

The two rooms share a rotated placement frame with their walkable floor, doorway, obstacles, seats and interaction points. The new breakfast stop uses the same café ordering, table service, eating, tipping and payment systems as manual play. The guest room supports rest. The trip selects a flat white, egg and bacon sandwich and 15% tip by default. The older hotel remains available via `?hotel`. Save keys retain the earlier project name for continuity.

## Compare the climb

After `npm run build`, run `node lab/companionReview.mjs --highlands` and open `dist/highlands.html`. The views below were captured at matching road stations during development, before the title change. Each pair shows the legacy and updated terrain.

| Station | Earlier frame | Revised frame | Draw calls | Triangles |
| --- | --- | --- | ---: | ---: |
| Ragged Point, 407.400 km | [Before](wanderlust/407400-before.png) | [After](wanderlust/407400-after.png) | 264 → 271 | 1,197,129 → 874,270 |
| Big Sur, 483.450 km | [Before](wanderlust/483450-before.png) | [After](wanderlust/483450-after.png) | 234 → 253 | 1,120,962 → 905,934 |
| Bixby Creek, 503.790 km | [Before](wanderlust/503790-before.png) | [After](wanderlust/503790-after.png) | 242 → 225 | 1,115,169 → 853,618 |
| Guest room | | [View](wanderlust/guest.png) | 296 | 1,125,526 |
| Café entrance | | [View](wanderlust/front.png) | 225 | 955,559 |
| Café table | | [View](wanderlust/breakfast.png) | 255 | 924,145 |

Chromium with SwiftShader, 1200 × 760, sampled frames. No WebGL errors in those captures. Hardware frame rate remains unmeasured. Production JavaScript is 45.32 MB (29.03 MB gzipped). The standalone game is 45.95 MB with 60 embedded map blocks. The large initial download remains a cost of the offline design.

The 104 km region between stations 403.2 and 507.2 km combines the Census alignment, a 20 m elevation grid, 10 m ground colour sampling and mapped land cover. The road profile is smoothed for play. The two-lane configuration, shoulder widths, bridge shapes, roadside cuts and driving limits are inferred. Some side roads only appear as scenery. This is a driving simulation with no real-time road conditions.

## Checks

- `npm run lab:morning` follows the character from the bedroom, through boarding, to the café, back to the car and onto the route toward Fort Point. Starting with $50, the test checks for $33.32 after breakfast. Use `REVIEW=/tmp/views` with an existing directory for room and table captures. Add `FACADE=1` for the separate exterior view.
- `SPINE=1 node lab/north.mjs` checks the long highway drive in simulation. The run reached the San Francisco approach in 576,404 steps with 39 service breaks. City connections were checked separately in both directions. This is segmented coverage of the journey.
- `node lab/coast.mjs` exercises coastal stops. `node lab/corridors.mjs` checks the geographic pack and placement changes. `LOGIC_ONLY=1 npm test` passed during development. The final production build and single-file launch passed, with external requests blocked during the standalone check.
