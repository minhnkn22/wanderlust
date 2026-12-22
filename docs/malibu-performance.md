# Malibu One · Real-time streaming, 19 December 2026

The [earlier drive](malibu-traffic.md) found an 860 ms gap at 16,704 m.
The unchanged game at a9522ae reproduced it at the same road boundary.
The camera was still about a kilometre from the pier. The seven-section
highway ring had just reached section 61, which contains the pier.

## Evidence

Single-browser runs on the M2 Mac mini with Chromium 160.0.8195.19, ANGLE
Metal, 1280 × 720 viewport, reduced motion and normal adaptive resolution.
Each starts a fresh browser and uses the creator, dune trail jump, assisted
approach to Moonbucks and the assisted drive to Malibu Pier. Only the last
leg is measured. The lab uses the full Three.js animation loop. Intervals
use wall time after rendered callbacks, independent of the simulation's
100 ms step cap. GPU presentation times are unknown.

| Run | Frames | Wall s | p95 ms | Max ms | Gaps >100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Before](../records/runs/california/malibu-frames-before.json) | 4,366 | 80.59 | 25.0 | 534.5 | 6 |
| [After](../records/runs/california/malibu-frames-after.json) | 4,400 | 81.01 | 25.7 | 131.8 | 2 |
| [Before, profile](../records/runs/california/malibu-profile-before.json) | 4,365 | 82.05 | 25.8 | 885.8 | 11 |
| [Combined trial, profile](../records/runs/california/malibu-profile-combined.json) | 4,232 | 80.56 | 27.5 | 153.5 | 4 |
| [After, profile](../records/runs/california/malibu-profile-after.json) | 4,186 | 77.88 | 26.4 | 180.5 | 3 |

The ordinary pair improved the worst gap by 402.7 ms. The 95th
percentile was slightly higher. The remaining two gaps were at 16,704.4
and 15,596.0 m. Both runs had traffic on every measured callback and
arrived at rest without recovery. The profiled runs have extra probes, so
compare each with the matching instrumented run.

No other test, browser or build was scheduled alongside these runs. The
host still had background services and substantial memory pressure.
System-wide `vm_stat` swap-in counts increased by 156,573, 220,320 and
145,595 pages (16 KiB each) over the three profile processes in order. These
counters cannot assign any single stall to paging.

The baseline profile measured 12.4 ms outside the callback at 16,704 m,
398.8 ms in the world update (385.8 ms creating section 61), 55.7 ms from
there to presentation code and 418.7 ms in the render phase. WebGL program
log queries and texture uploads blocked the JS thread during that draw.
Those calls can wait for earlier GPU work. The profile also caught the
game building sectors 27 and 28 in fetch continuations for 125.3 and
235.5 ms. Treating everything between callbacks as browser delay would
miss both stalls.

In the combined trial the section was ready by 16,704 m. The 153.5 ms
interval included 15.6 ms in update, 34.3 ms in animation and 91.9 ms in
rendering. The two housing sectors finished in 0.0 and 0.3 ms at
activation. Their earlier preparation still counts in frame times. The
remaining slow samples include terrain rows, shader log queries and work
during preparation. The trial preceded an error-handling adjustment for
malformed sector inputs.

In the final profile, section 61 again took less than 0.1 ms to finish.
The pier frame still took 180.5 ms with 45.3 ms in animation and 112 ms
in rendering. Sectors 27 and 28 each took 0.1 ms to finish. Two further
gaps of 151.3 and 121.0 ms at 16,881 and 17,372 m included 127.8 and
85.7 ms in world updates during terrain swaps. The original terrain grid
remains synchronous because it also provides the current ground height
and deformable surface. Profile that path separately before changing it.
These tests establish a reduction in the worst observed stalls on this
segment. They leave long-drive memory use, other devices, actual displayed
frames and sustained frame-rate targets open.

## Implementation

- [Highway](../src/coast.js) and [buildings](../src/architecture.js) use
  their original geometry recipes, seeds, rings and disposal paths. Each
  prepares at most one detached neighbour in the last 120 m before a
  crossing, in either direction. [Generator steps](../src/streaming.js)
  share a 3 ms target per builder per update. One indivisible operation
  can exceed that. Construction and memory use now begin earlier.
- Activation finishes any outstanding recipe synchronously. Sector map
  rows and collision bounds become active together with the node. Fetched
  sectors still depend on data arrival. A jump uses the same builder,
  including the original inline JSON path offline. No clock, traffic,
  quality, save or destination changes.
- [Photography](../src/film.js) uses Three.js 0.187's `compile` on the
  detached section with the game scene and current render target, then
  `initTexture` for one ready material image per frame. It needs the
  returned material set and never waits on a shader readiness promise.
  This costs earlier GPU allocation and can prepare unused materials if
  the driver turns back. No additional library, art or asset conversion.

## Reproduction

Run each command separately on Node 24. The scripts close their loopback
servers and Chromium processes on exit.

```sh
dev-server run --name malibu-drive -- node lab/malibuRealtime.mjs
PROFILE=1 dev-server run --name malibu-profile -- node lab/malibuRealtime.mjs
dev-server run --name malibu-streaming -- node lab/streaming.mjs
```

For a baseline profile use the same lab file with the a9522ae sources.
The optional Playwright probe records all intervals above 75 ms, highway
loads and sector activations. The five phase durations partition the
interval. `loads` contains cache creation and selected WebGL calls over
3 ms, nested within those phases. `sectors` measures construction left
at activation, which can run between frames or in an update. The early
baseline probe also retained the three approach sectors in its first
sample. Exclude those from analysis of the measured leg. Sub-millisecond
durations can round to zero. All intervals still count in the summary.

## Local checks

- [Streaming](../lab/streaming.mjs) passed with inline geographic data
  and no sector requests. Northbound and southbound approaches both
  activated sector 27 with 518,585 vertices and 40 positive contact
  samples. The check verifies that its bounds stay inactive until entry.
  The prepared pier section mounted by identity in both directions.
  Prepared, interrupted and cold loads each yielded 1,121,766 vertices.
- `dev-server run --name malibu-restart -- npm run lab:malibu-trip`
  passed five launches with the original simulated steps, automatic and
  manual saves, coffee, seats, return to the car and onward destination.
- `dev-server run --name malibu-pier -- node lab/pierStudy.mjs` passed
  all six fixed views. Repeating the isolated study with the three pier
  modules from a9522ae through a temporary Vite loader gave identical
  JPEG bytes, draw calls and triangles. [Hashes and costs](../records/runs/california/malibu-pier-parity.json)
  cover immediate construction in the study. Full moving-frame pixel
  equivalence and standalone packaging were outside this check.
- Passed `node lab/pierLayout.mjs`, `node villas.test.mjs`,
  `node lab/coastBands.mjs`, `node vehicle.test.mjs`,
  `node lab/validate.mjs check` and `git diff --check`. The full regression suite and production build passed on 29ba04d.

## Release verification

Opus cleared 29ba04d. After npm test ended, the [separate repeat](../records/runs/california/malibu-frames-confirm.json) recorded 4,236 rendered callbacks in 80.41 seconds with active traffic and zero recoveries. The largest gap was 154.6 ms at 16,704 m. Five exceeded 100 ms and p95 was 28.1 ms. The large reduction in the peak held, but typical frame times did not improve. The published game accelerated with both defaults, and the standalone file accelerated with networking disabled. These checks do not cover other hardware or an entire real-time California trip.
