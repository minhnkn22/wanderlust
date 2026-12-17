# Street-level review · Santa Monica

## Evidence and scope

[Source ledger](benchmarks/photos.json) includes the Ocean Avenue [sidewalk](benchmarks/photos/ocean.webp) and [road](benchmarks/photos/center.webp) by Benoît Prieur (July 2022, CC0), [1355 Ocean](benchmarks/photos/facade.webp) by Cayambe and [Third Street](benchmarks/photos/third.webp). Compare curb colors and sidewalk joints, single-storey awnings below staggered upper floors, narrow signs, recessed glazing, decks and contrasting fascia trims. These are visual references only.

District geometry and road labels come from the existing mapped packs documented in DATA.md. Widths, setback-based classification, roof, apartment and shop details, pole and drainage placements are inferred. The 16 businesses in src/builder/shopfronts.json are invented background art. These shells retain their original collisions and have no interactions. Authored venues keep their own entrances and actions.

## Reuse

Assign exact mapped road labels to corridor types in the versioned pack. Santa Monica, San Francisco and Cross Creek use the same planning code. The nearest eligible facade carries a local tangent, outward normal and road setback in metres. Retail and studio elevations use different widths. Gallery railings and path slabs can also dress residential plots. Each street run stops curb pieces and utility lines at junctions. The 6 cm lip is cosmetic, poles have solid footprints.

Existing Poly Haven scans feed street-aligned gutter wear, repairs, aggregate and concrete slab divisions. One generated 768 × 768 atlas takes about 3 MiB with mipmaps. No additional downloaded imagery. New renderer, planner and data files total approximately 7.9 kB gzipped as source, excluding integration edits. Signs and detailed shop geometry load by 170 m cell within 238 m and persist until 315 m.

## Morning comparisons

| Location | Earlier calls / triangles | Updated calls / triangles |
| --- | --- | --- |
| Dewey | [277 / 1,178,558](frontages/before/dewey.jpg) | [328 / 1,451,774](frontages/after/dewey.jpg) |
| Market | [188 / 1,059,819](frontages/before/market.jpg) | [398 / 1,498,791](frontages/after/market.jpg) |
| Pier Avenue | [221 / 1,281,116](frontages/before/pier.jpg) | [341 / 1,791,872](frontages/after/pier.jpg) |

Chromium software WebGL, same cameras and morning hour, no GL errors. Whole frames include concurrent vegetation and shading work and differing stream histories. Treat the increase as a profiling priority. Laptop frame rate remains unverified. Market revealed repeated Half Tide signs across the street. A subsequent change separates facing tenant pools where capacity permits and adds decals and upper balconies. These last changes have CPU geometry coverage only.

Run from the repository root. The first three checks passed. Fixtures cover angles, both sides, reordered roads, a new district, swept clearance, atlas UVs and geometry budgets (544 to 1,048 triangles per sample 30 m frontage).

```sh
node lab/frontages.mjs
node lab/facades.mjs
node lab/living.mjs
REVIEW=/tmp/walls SHOTS=dewey,market,pier node lab/frontageReview.mjs
```
