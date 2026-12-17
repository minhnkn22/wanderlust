# A morning in Santa Monica

The guest room, car, first turn, residential junction and breakfast views are captured on one continuous morning drive. Compare them by running `node lab/companionReview.mjs --living` after the production build and opening `dist/living.html`. The source PNGs are in [living](living).

## Cost

Chromium in Playwright, WebGL 2 through SwiftShader at 1200 × 760, quality 1. Fixed simulation steps and camera. WebGL reported zero errors at the five sample points in both versions. These are draw costs for individual frames. They do not measure frame rate or establish playability on integrated graphics.

| View | Calls before → after | Triangles before → after |
|---|---:|---:|
| Guest room | 296 → 392 | 1,125,526 → 1,471,058 |
| Driver door | 201 → 269 | 1,013,989 → 1,196,921 |
| First turn | 188 → 241 | 944,855 → 1,083,726 |
| Residential junction | 187 → 246 | 909,056 → 1,206,145 |
| Café table | 255 → 304 | 924,145 → 1,111,069 |

The production JavaScript is 45.35 MB, 29.05 MB gzipped. The self-contained build is 45,966,813 bytes. District detail increases runtime geometry and resident collision data. The street pass streams garden cells, reduces the meshes of distant parked vehicles and releases the added geometry of outlying blocks. The room view still draws substantial outdoor geometry. Measure target hardware and evaluate interior occlusion before increasing density.

## Evidence

- `node lab/living.mjs` checks moved intersections, unsplit lines, reordered venue and resident records, walk speed, identity across visits, clock boundaries, seat conflicts and per-venue order memory.
- `STREETS=1 MORNING=1 REVIEW=/tmp/views node lab/north.mjs` writes the five captures to an existing directory. The opening drive passed from the rental to breakfast, through payment ($16.68), back to the vehicle and onto Highway 1. The road painter uses inferred intersection gaps. After inspecting the drive, the ground was subdivided to prevent an oversized grass surface from obscuring the asphalt.
- `REGULARS=1 node lab/north.mjs` starts from the breakfast table, orders a flat white, saves, clears the in-memory order log, restores it, recalls the paid order, verifies an occupied chair and greets Kit.
- `LOGIC_ONLY=1 npm test` passed during development, including both cafés after hours, waiting and returning to the counter. The final road paint, audio and tiled ground pass was checked with a fresh morning drive and production build. Browser audio was not assessed by ear. The standalone smoke test blocked external requests and found all 60 embedded map blocks.

## Scope

The named locals follow time windows at selected locations. Activity between appointments is implicit. Walking paths are short authored stretches and the people do not navigate across the whole district. A player already in a chair keeps it. Repeating a purchase restores the items at current prices and leaves the new tip up to the player. Waiting until opening uses the existing rest calculation. Cafés remain walkable while service is closed. The schedule, facades, parked vehicles, lot details and ambient lighting are interpretations. Local street traffic and signals still need broader simulation.
