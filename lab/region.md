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

## Step two: rough verge cover

`bluffs()` in `src/headlands.js` now takes a ground lookup from `src/coast.js` and scatters six grass and scrub card clumps per side on each 6 m slab, 7–20 m from the centre line, on the terrain surface. Spots that are built on, paved or well below the road are skipped. It also runs across surveyed scenic ground, where the older scatter is switched off because it assumes the road's height.

| View | Pair | Draw calls | Triangles (both steps) |
| --- | --- | --- | --- |
| `bayRun` | ![](region/verge-bayRun.webp) | 185 → 204 | 932,253 → 966,239 |
| `topanga` | ![](region/verge-topanga.webp) | 170 → 187 | 661,438 → 692,626 |
| `lasTunas` | ![](region/verge-lasTunas.webp) | 146 → 161 | 481,733 → 510,893 |

Honest reading: the change is subtle. Verges and the back of the beach are no longer empty, but the clumps are small and the dirt between them is still flat. Two attempts were dropped: the detailed tuft model added 10–20% triangles and could not be seen from the driving seat, and the small-rock model read as dark boulder piles at any useful size. Draw calls rose by about 10% across both steps, which matters more than triangles on integrated graphics and has not been measured on hardware.

## Step three: what did not work

- The verge clumps now share the existing seedling layer of each road chunk. This was meant to cut draw calls. Measured again at bayRun, topanga, corral and lasTunas, calls and triangles are identical to step two (204, 187, 189, 161 calls), so it saved nothing; the added calls come from the per-tile understory layers, which stay separate so the economy setting can hide them.
- Two shader attempts to break up the flat dirt had no visible effect at bayRun and were reverted. A debug tint showed that neither the shoulder colour in `src/environment.js` nor the shoulder block in `src/terrainRelief.js` shades that verge. That was wrong on one point: the terrain material does shade the verge, but the noise threshold in those attempts was never reached.

## Step four: patchy verge ground

The final colour write in `src/terrainRelief.js` now breaks the inland verge, from about 4 to 20 m off the road centre on near-level ground, into stride-sized patches: dry thatch tint away from the edge and darker fines elsewhere. The pattern is the difference of two offset samples of the existing brush texture, so it needs no new asset and is centred whatever the texture's mean. No extra draw calls or triangles (bayRun 204, lasTunas 161, topanga 187, corral 189 calls, unchanged).

![Before left, after right: bayRun above, lasTunas below](region/ground-pairs.webp)

Honest reading: visible as soft mottling when you look for it; it does not transform the verge. The sea-side verge and the beach are untouched. The before and after frames are a few metres apart because the capture is not frame-exact.

## Step five: beach detail, not achieved

Two attempts to add a wrack line, damp band and trodden sand had no visible effect at topanga and were reverted. A debug tint showed the shore branch in `src/strandScene.js` does not run on that beach, and the same terms in `src/terrainRelief.js` did not show either, so which values shade that sand is still unknown. Guessing at shader inputs from captures has now failed four times out of five. Before more ground work, add a lab probe that reports the material and the shader's zone values under a chosen pixel.

## Step six: ground probe and sand variation

`PROBE=ground` on `lab/benchmarks/capture.mjs` (or `&probe=ground` in the game URL) repaints terrain with its zone values: red sand weight, green height in 2 m bands, blue shore zone. It showed why the beach attempts failed: at topanga the beach is a level sand shelf with full sand weight, no height fall toward the water and no shore zone, so there is nothing to place a tide line on. A wrack line there needs a distance-to-water value in the terrain data, which is a geometry change, not a shader tweak.

With that known, dry sand now varies in drifts a few metres across with darker trodden hollows near the camera. No new assets, draw calls or triangles.

![Before above, after below, topanga](region/sand-pair.webp)

Honest reading: faint. The beach is still an empty flat shelf; it needs slope to the water, a tide line, and objects.

## Next, in order

0. Give beach tiles a distance-to-water value and a fall toward the sea, then the tide line.
1. Bring draw calls back down: the understory layers add about 17 calls a view.
2. Beach detail: wrack line, footprints and sparse props through the sand shader and scatter.
3. Plant cards: denser, lit cards or low-poly models near the camera.
4. Café block and car park surfaces.
5. Re-capture all seven views at dawn, noon, dusk and night, then apply the recipes along the route.
