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

## Step seven: scanned finishes on the shared building shell

How buildings got their surfaces before this step: every generic building (district blocks, highway parcels, Monterey and Santa Cruz houses, wharf halls, the landing café) draws with one material, `buildings` in `src/environment.js`. It was vertex colour multiplied by the grey level of one stucco scan, projected along world X or Z. Roofs were flat colour. Brown walls were "timber" by a colour test. Sidewalks already use the Brushed Concrete scan (`src/townPaving.js`). Kerbs are flat-colour strips in `src/curb.js`. The Malibu house fronts and the Ocean Avenue study blocks use the stone, cedar and coral scans in `src/surfaces.js` and are not part of the shared shell.

What changed:

- `src/builder/finishes.json` registers four surfaces: `plaster` (default), `brick`, `clay` and `plain`. `src/finishes.js` gives the shared shell a plane frame in metres for every wall and pitched roof (exact on rotated parcels and far from the origin), scanned relief, and for brick and clay the scan's colour with its mean divided out, so the regional palette still sets the hue.
- A façade family in `src/builder/facades.json` now names its wall `surface`, its pitched `roof` and an optional `masonry` share. `court` (Santa Monica, Malibu, Ventura) and `sash` (San Francisco) take brick on 16% and 20% of buildings; `tile` (Santa Barbara, Lompoc, Morro harbour) takes clay tile on gables and aprons. The brick shares and brick colours are invented, not surveyed.
- The surface travels per wall in the existing `elevation` attribute (`WallBatch.wall`, new `WallBatch.blank` and `WallBatch.roof`), so there is no per-building special case and no new draw call.
- Fallback: Light graphics and the adaptive economy state switch the scans off (`scanDetail()`); `?scans=off`, or `QUERY=scans=off` on the capture script, forces it.

Three fixed views were added to `lab/benchmarks/views.json` because the stock views stand too far from generic buildings: `smWalls`, `malibuWalls`, `tileWalls`. Before is the previous commit served through `GAME_SOURCE`; left is before, right is after.

| View | Pair | Draw calls | Triangles |
| --- | --- | --- | --- |
| Santa Monica, `smWalls` | ![](region/finish-smWalls.webp) | 421 → 421 | 2,238,721 → 2,238,721 |
| `smWalls`, crop | ![](region/finish-smWalls-crop.webp) | | |
| Santa Monica, `pierAve`, crop | ![](region/finish-pierAve.webp) | 438 → 438 | 2,024,010 → 2,024,010 |
| Malibu, `malibuWalls` | ![](region/finish-malibuWalls.webp) | 248 → 248 | 1,380,294 → 1,380,294 |
| Lompoc, `tileWalls` (second context) | ![](region/finish-tileWalls.webp) | 306 → 306 | 855,719 → 855,719 |
| `tileWalls`, scans off left, on right | ![](region/finish-tileWalls-fallback.webp) | 306 → 306 | |

Stock views re-captured in the same session, before → after draw calls: `deweyGate` 254 → 254, `bayRun` 204 → 204, `surfLine` 295 → 295, `topanga` 187 → 187, `corral` 189 → 189, `lasTunas` 161 → 161, `carbon` 593 → 593, `shore` 478 → 478, `main` 472 → 472. `pierAve` read 396 in one baseline run and 438 in the matched before and after runs, so a single run is not a stable baseline for that view.

Download: five new maps, 601,300 bytes, inlined. `dist/assets/index-*.js` 65,609,667 → 66,416,630 bytes (+806,963) and `dist/Wanderlust.html` 81,690,424 → 82,497,672 bytes (+807,248).

Honest reading:

- **Visible.** Brick buildings read as brick, with mortar and tone variation, where they were flat cream or terracotta paint. Clay tile aprons and gables read as tile in Lompoc. Both hold at street distance.
- **Barely visible.** Plaster relief. At 5 m and more the stucco grain is below a pixel; the plaster walls look the same as before apart from the corrected mapping on oblique walls.
- **Not changed.** Malibu. The house fronts there already use scanned stone and cedar, the rest is white plaster, and Malibu's roofs are flat. The `malibuWalls` pair shows no difference worth claiming. The gain in the reference region is in Santa Monica's generic blocks only.
- **Weak points.** On a brick building only the walls built by `WallBatch` carry brick; trim, returns and porches stay in the family's paint colour. Distant brick shows slight moiré in the software renderer. Flat roofs, kerbs and paving were left alone: the sidewalk was already a scan, and kerbs are 20 cm strips that did not rank among the weakest surfaces.
- **Regression caught and fixed.** The first version fed the relief normal to the room interiors behind windows and speckled them; windows now read the flat wall normal.
- **Broken stock views, not caused by this step.** `city`, `shoreline` and `bush` render from inside geometry on the previous commit too.

Checks: `node lab/finishes.test.mjs` (register, pinned hashes, byte budget, data references, unchanged earlier choices for 3,000 footprints, a moved data-only pack at three wall rotations, a batch without roof support), added to `npm run lab:benchmarks`. Not verified: frame rate and texture memory on real hardware; the per-asset CC0 statement, because polyhaven.com pages were blocked here (see [ASSETS.md](../ASSETS.md)).

## Step eight: palms and near-camera trees, nothing adopted

Today palms are generated meshes (`src/palms.js`, 704–832 triangles, a generated frond atlas, the Palm Tree Bark scan) and broadleaf trees are crossed plates from the chaparral atlas.

- **Palms.** Poly Haven lists 522 models and no palm of any species. ambientCG returns no result for "palm" and has no tree model beyond a stump. No CC0 palm was found on either permitted source, so the generated palm stays.
- **Trees.** Poly Haven has CC0 trees, but only as full-detail exports: Jacaranda Tree 3,863,832 triangles in a 208 MB buffer, Tree Small 02 2,062,487 triangles (95 MB), Island Tree 02 1,072,213 triangles (41 MB). Most of each is individual leaf and twig geometry (62% leaves on the Jacaranda, 94% on Tree Small 02). Plain decimation to a browser budget (10–15 thousand triangles) would leave a trunk with a few oversized leaves. A usable conversion has to bake leaf clusters onto cards, which needs a baking step (Blender, or an in-browser bake) that was not built in this pass. Nothing was downloaded beyond the 9 kB glTF headers, and nothing was adopted.
- **If this is picked up.** Jacaranda is the best fit for Santa Monica streets. Bake its crown to four to six cluster cards plus a decimated trunk, behind the existing tree anchors, and compare against the current plates at `pierAve` and `main` before keeping it.

## Next, in order

0. Give beach tiles a distance-to-water value and a fall toward the sea, then the tide line.
1. Bring draw calls back down: the understory layers add about 17 calls a view.
2. Beach detail: wrack line, footprints and sparse props through the sand shader and scatter.
3. Plant cards: denser, lit cards or low-poly models near the camera. A baked Jacaranda is the candidate (step eight).
4. Café block and car park surfaces; flat roofs, kerbs and brick on trim and returns (step seven).
5. Re-capture all seven views at dawn, noon, dusk and night, then apply the recipes along the route.
