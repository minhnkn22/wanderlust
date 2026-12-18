# Wanderlust • Reference region pass

The goal is to bring one region to the best standard the browser build can hold, through shared systems, then let every other mile inherit it. The reference region is the Santa Monica opening and the Malibu coast. This note records each step with matched views, cost and what did not work.

## Audit, before any change

Seven fixed benchmark views (`bayRun`, `topanga`, `lasTunas`, `surfLine`, `corral`, `deweyGate`, `berkeley`) at 1280 × 720, Cinematic setting, Chromium software rendering.

- **Holds up:** road surface and markings, sky, sea, sun glare, power lines, the Malibu house fronts, the Dewey Street garden.
- **Weakest, in order:** hillsides are a smooth slope with a speckle texture and almost no plants; verges are flat dirt with widely spaced shrubs; beaches are flat sand with little on them; shrub and tree cards look flat up close; the café block and its car park are plain boxes on flat grey paving; people (see [the people note](people.md)).

## Step one: understory on inland slopes

`understory()` in `src/canopyRecipe.js` gives the chance of low scrub at a point by distance from the road. `hills()` in `src/coast.js` collects inland terrain vertices 26–200 m from the road, then places up to four low plants per cell on the finished triangles with a separate seed, so existing plants keep their positions. Near-vertical faces stay bare. The layer casts no shadows and is hidden on the Light setting and when the adaptive setting drops to economy.

Left is before, right is after.

| View | Pair | Draw calls | Triangles |
| --- | --- | --- | --- |
| Malibu, `bayRun` (crop) | ![](region/slope-bayRun.webp) | 185 → 195 | 932,253 → 945,185 |
| Malibu, `corral` (crop) | ![](region/slope-corral.webp) | 172 → 180 | 520,836 → 532,282 |
| Gaviota, `gaviotaPass` | ![](region/slope-gaviotaPass.webp) | 169 → 133 | 443,312 → 450,406 |
| Point Mugu, `muguBend` | ![](region/slope-muguBend.webp) | 137 → 145 | 888,789 → 944,689 |

The Gaviota and Mugu "before" frames are the repository's stored captures, so their draw-call differences include earlier unrelated changes. The Gaviota pair was captured with a stricter slope limit than the final one.

Honest reading: slopes now carry plants with silhouettes on the ridgelines, and open fields such as Gaviota gain depth. The gain is modest on the Malibu `bayRun` slope, where house lots and road reserves exclude much of the ground. Plants are still crossed cards and look flat at close range. Nothing here touches verges, beaches or buildings yet.

Checks: `node lab/understory.test.mjs` (in `npm run lab:roadtrip`), `lab/coastBands.mjs`, `lab/woodland.test.mjs`, `lab/bluffs.mjs`, `lab/relief.mjs`, `lab/rangeGrid.mjs` and `lab/canopy.test.mjs` pass. Not verified: frame rate on real hardware, tile build time while driving, and the many views not captured.

## Next, in order

1. Verge ground cover: grass tufts, pebbles and litter beyond the surveyed stretch, placed on the terrain surface.
2. Beach detail: wrack line, footprints and sparse props through the sand shader and scatter.
3. Plant cards: denser, lit cards or low-poly models near the camera.
4. Café block and car park surfaces.
5. Re-capture all seven views at dawn, noon, dusk and night, then apply the recipes along the route.
