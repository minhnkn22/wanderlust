# Malibu One · Terrain crossings and slope planting

## What crossed the frame boundary

The [road and housing profile](malibu-performance.md) left a separate
terrain cost. On 06385e2 the Moonbucks to pier drive entered 14 new rows
of seven 160 m cells each. The normal run spent 653.2 ms building those
98 cells on their entry frames. Two rows cost 85.8 and 91.2 ms. The largest
whole-drive gap came at section 61, where no terrain row entered.

The [highway world](../src/coast.js) now advances the same terrain recipe
used by jumps with [advanceBuild](../src/streaming.js). It yields between
strips of grid samples, batches of ground cover and mesh assembly. The
whole detached set gets one 3 ms target per world update. A single step
can take longer. Preparations count in the driving times below.

* [Prediction](../src/terrain.js) uses the last movement in world XZ and
  looks ahead 64 m. It works even if route station stays fixed. Either
  axis can cross first on a diagonal, so the maximum is two rows and
  one corner, 15 detached cells. A turn can discard unfinished work.
* Only the original 49 mounted cells serve contact. A crossing takes
  the prepared group by identity or completes outstanding work inline.
  A jump can still pay for a cold load. Pressure edits stay on the mounted
  tile until its original eviction, including through a reversal.
* The road projection searches 2,200 m each way. A prepared tile can be
  reused only if the tree region agrees and no segment entering or leaving
  that search could beat a shared point on the road. The conservative
  test expands the centre-to-road distance by twice a 120 m radius to
  cover corners and offset roots. Ambiguous bends use cold construction.

## Matched drives

Measured on the Mac mini, Apple M2, Chromium 160.0.8195.19, ANGLE Metal,
1280 × 720 viewport, reduced motion, active traffic, adaptive resolution.
Each drive used a fresh Chromium process and the usual game animation
loop. Runs were serial with no build scheduled alongside them. Intervals
are wall time between rendered callbacks and include time outside the
callback. GPU presentation times are unknown. The sample is small and
host stalls can dominate a maximum.

| Drive | Rendered intervals | p95 ms | Maximum ms | Over 100 ms | Worst crossing ms | Worst row load ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Normal before](../records/runs/malibu/terrain/normal-before.json) | 4,265 | 27.6 | 214.2 | 7 | 141.4 | 91.2 |
| [Normal after](../records/runs/malibu/terrain/normal-after.json) | 4,333 | 26.6 | 675.5 | 5 | 43.2 | 0.3 |
| [Normal repeat](../records/runs/malibu/terrain/normal-repeat.json) | 4,234 | 25.7 | 147.4 | 1 | 54.9 | 0.3 |
| [Light before](../records/runs/malibu/terrain/light-before.json) | 4,521 | 19.9 | 1,734.4 | 20 | 212.2 | 178.9 |
| [Light after](../records/runs/malibu/terrain/light-after.json) | 4,570 | 19.2 | 176.5 | 6 | 27.1 | 0.1 |

The crossing column includes all frame work. Row load sums the seven
numeric `i:j` entries in each crossing's `loads`. Sub-millisecond timers
can round to zero. In normal mode the 14 crossing frames totalled
1,094.1 ms before and 469.9 ms after. Preparation used 196 slices
(647.7 ms total, 4.7 ms p95, 27.2 ms maximum) and activation took 1.3 ms
in total. The change spreads nearly the same construction cost over time.
Light used 184 preparation slices (522.6 ms total, 3.7 ms p95, 9.1 ms
maximum) and 0.2 ms in total at activation. All five runs arrived at
rest with traffic active on every measured callback and zero recoveries.

The normal maximum **worsened** at 16,753 m. This interval spent 386.2 ms
outside the callback, 255.0 ms in animation and 0.2 ms in world update.
It had no terrain activation or preparation. The Light baseline maximum
at 17,682 m included 1,682.1 ms in animation. Neither observation diagnoses
the source of those waits or rules out indirect memory pressure.
On the repeat, the longest gap was back at section 61, 16,704 m.
The 14 crossings totalled 482.6 ms and preparation peaked at 31.0 ms.
The reduction at terrain boundaries held. The worst interval on the
entire drive still varied substantially.

## Coastal planting

The [region study](../lab/region.md) added low cover from 26 m inland.
Fixed views at 16,540 and 17,100 m showed an exposed strip between the
roadside agaves and taller scrub, especially in Light. In the dense local
survey, [bankPlant](../src/canopyRecipe.js) tapers from short dry grass
to taller sage between 13 and 34 m inland. It follows the existing
understory patches. Distribution and height are artistic estimates.
Four attempts per eligible cell use a separate deterministic stream.
Roots sample the finished triangles and skip steep faces, streets and
parcels. The plants share the standing grove in both modes. The existing
Light switch for distant understory remains intact.

This uses the [registered foliage atlas](../ASSETS.md), habitat wind
and [paired cards](../src/habitatShape.js). No new library, texture,
terrain sampler, save field or network fetch. The three runtime sources
grew by 5,311 bytes, or 1,626 bytes comparing individually gzipped files.
Production bundle measurements belong to the assembled build.

The [fixed views](../lab/terrainViews.mjs) use the game's walking and
driver cameras, stopped, clear afternoon, no traffic, full film pipeline.
The [before](../records/runs/malibu/terrain/before/views.json) and
[after](../records/runs/malibu/terrain/after/views.json) eye positions,
angles and fields of view matched exactly at 1280 × 720. WebGL reported
no errors. Counts include secondary passes.

| Road m · setting · view | Images | Calls | Triangles |
| --- | --- | ---: | ---: |
| 16540 · normal · walk | [before](../records/runs/malibu/terrain/before/16540-normal-walk.webp) · [after](../records/runs/malibu/terrain/after/16540-normal-walk.webp) | 559 → 573 | 3,070,525 → 3,100,343 |
| 16540 · normal · driver | [before](../records/runs/malibu/terrain/before/16540-normal-driver.webp) · [after](../records/runs/malibu/terrain/after/16540-normal-driver.webp) | 799 → 807 | 3,927,332 → 3,956,772 |
| 16540 · light · walk | [before](../records/runs/malibu/terrain/before/16540-light-walk.webp) · [after](../records/runs/malibu/terrain/after/16540-light-walk.webp) | 197 → 202 | 1,061,392 → 1,070,208 |
| 16540 · light · driver | [before](../records/runs/malibu/terrain/before/16540-light-driver.webp) · [after](../records/runs/malibu/terrain/after/16540-light-driver.webp) | 329 → 333 | 1,391,598 → 1,401,842 |
| 17100 · normal · walk | [before](../records/runs/malibu/terrain/before/17100-normal-walk.webp) · [after](../records/runs/malibu/terrain/after/17100-normal-walk.webp) | 372 → 372 | 1,969,009 → 1,986,977 |
| 17100 · normal · driver | [before](../records/runs/malibu/terrain/before/17100-normal-driver.webp) · [after](../records/runs/malibu/terrain/after/17100-normal-driver.webp) | 532 → 533 | 2,367,098 → 2,388,746 |
| 17100 · light · walk | [before](../records/runs/malibu/terrain/before/17100-light-walk.webp) · [after](../records/runs/malibu/terrain/after/17100-light-walk.webp) | 206 → 207 | 1,009,883 → 1,026,603 |
| 17100 · light · driver | [before](../records/runs/malibu/terrain/before/17100-light-driver.webp) · [after](../records/runs/malibu/terrain/after/17100-light-driver.webp) | 339 → 339 | 1,409,624 → 1,421,984 |

Across these views the increase was 0–14 calls and 0.74–1.66% in
triangles. Reusing a grove can still expand its culling bounds or give
an empty cell its first visible batch. An earlier seven-attempt trial
added as many as 51,458 triangles. The final four-attempt recipe keeps
some exposed soil. It leaves the agave models and the larger plants
unchanged. The extra cover is easiest to see between the agaves and the
back wall at 17,100 m in Light. It is subtle from the driver's seat at
16,540 m. There is no photo match or night comparison here.

## Contact and memory

The [inline streaming check](../lab/streaming.mjs) passed from both
directions, including fixed-station lateral movement in Light, a reversed
approach, a one-step preparation and a cold jump. The 71,186-vertex dune
matched cold attributes and indices exactly. Both foot and tire pressure
changed the contact and drawing buffers by 14 and 32 mm respectively.
The original pier and facade checks also passed, including all 40 contact
samples in each direction. [Run log](../records/runs/malibu/terrain/streaming.log).

The detached row containing the dune held 12,676,424 bytes in geometry
attributes and indices. This excludes generator state, CPU height grids
and object overhead. Other rows can cost more. Long
drives, repeated direction changes and other hardware remain unmeasured.

## Reproduce

Use Node 24 and run these separately. For the baseline drives and
views, use these probes with the runtime sources from 06385e2. The drive
probe selects Light after character creation when requested. It retains every terrain
activation, including crossings below the original 75 ms threshold.

```sh
PROFILE=1 dev-server run --name terrain-normal -- node lab/malibuRealtime.mjs
PROFILE=1 LIGHT=1 dev-server run --name terrain-light -- node lab/malibuRealtime.mjs
REVIEW=dist/terrain dev-server run --name terrain-views -- node lab/terrainViews.mjs
dev-server run --name terrain-streaming -- node lab/streaming.mjs
node lab/terrain.test.mjs
node shoreline.test.mjs
```

The pure terrain test checked all eight movement directions, a folded
road, both planting sites and 50 reusable cells against the original
projection. Shoreline, understory, canopy, woodland, coast bands, bluffs,
relief, range grid, pier layout, villas, vehicle and site validation also
passed. Full regression, production build and release checks are reserved
for integration.
