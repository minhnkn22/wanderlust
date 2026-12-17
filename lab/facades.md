# Mapped buildings from the street

This pass works on the existing footprints. The district block shell and the highway survey rectangle share a local elevation recipe. The separate Big Sur ring renderer uses the same palette and pitched-roof fitter. Existing landmark, porch, villa, venue and close framed storefront recipes retain their own detail. Ground contacts, collision footprints, doors into playable venues and save keys are unchanged. Openings in background buildings are visual.

## Evidence and interpretation

I reviewed the local guide photographs. [Pacific photo records](../src/builder/pacificPhotos.json) contain original file links, authors and licences. No image pixels were extracted for the new geometry.

| Reference in the guide | Observation | Inference for the surrounding buildings |
|---|---|---|
| [Third Street](../src/assets/journey/third.webp) and [Ocean Front Walk](../src/assets/journey/venice.webp) | Sun-bleached stucco, tall shop windows and strong canopy colours | Wider ground-floor glass, divided lights, folded canvas and darker reveals |
| [Lompoc](../src/assets/journey/lompoc.webp) and [Santa Barbara](../src/assets/journey/barbara.webp) | Tile, plaster and low rooflines | Selected low buildings use terracotta pitches, short aprons and arched openings |
| [Gorda](../src/assets/journey/gorda.webp), [Morro Bay](../src/assets/journey/morro.webp) and [Santa Cruz](../src/assets/journey/cruz.webp) | Low roadside buildings and mixed coastal colours | Weathered siding, quiet paint and contrasting trim. Sloping parcels get a darker exposed base with visible posts |
| [Union Square](../src/assets/journey/hotel.webp) and [Market Street](../src/assets/journey/sf.webp) | Closely spaced openings in multistorey blocks | Narrower sash rhythm and a projecting three-sided bay motif on selected lower blocks |

The aerial references support massing only. Bay projections, windows, shed doors, roofs, finishes and occupancy are inferred regional variations. No parcel-by-parcel photograph match, interior survey or location-specific reflection is implied. Industrial roofs, clerestories and loading doors are generic interpretations of the existing land-cover and area rules.

## Reuse

[Family data](../src/builder/facades.json) version 1 maps district styles and route chapter photo keys to finishes, with terrain classes as fallback. Use the same family IDs in another pack. Colours are sRGB and pitch is in metres. [Elevation and roof recipes](../src/facades.js) work on metre coordinates with Y up. A wall uses 0–1 along an edge, metres above the base and metres outwards. Projecting bays start above pedestrian height. The roof fitter rejects complex and strongly skewed rings and retains the flat triangulation under each cap. Of the 255 Big Sur rings tested, 170 qualify before visibility and road clearance filters. Timber and stone supports follow corner heights from the same terrain sampler.

[WallBatch](../src/wallBatch.js) packs integer bay coordinates and stable per-face values in eight bytes per vertex in participating shell batches. It keeps the shell draw and uses the original building material where there are no patterned walls. Nearby windows reuse the loaded Kiara Interior and Illovo Beach Balcony panoramas and the shell's White Stucco texture, all existing Poly Haven CC0 sources in [DATA.md](../DATA.md). The original recipes and shader require no new binary assets or conversion. The two new modules and JSON together are about 13 KB in source and 5 KB gzip, excluding integration edits.

## Fixed camera checks

Run `node lab/facades.mjs` for the pack, a reordered data-only district fixture, three wall rotations, clearance, geometry budgets and the measured highland footprint rings. Run `REVIEW=/tmp/walls node lab/facades.mjs` to compile the shaders and render the isolated production building functions in Chromium. `node lab/miles.mjs` checks the existing highway assets.

These comparisons use three controlled footprints, a fixed 41-degree camera, the same light rig and 1120 × 560 images. The cost excludes ground and lighting. It counts geometry and vertex buffers across shell and glass meshes, with ordinary three-storey blocks in both captures. More fragment work replaces per-window geometry. The counts do not predict frame rate or costs of the separate highland pass.

| View | Before | After | Triangles before → after | Buffer bytes before → after |
|---|---|---|---:|---:|
| Town | [Day](facades/before/district.jpg) | [Day](facades/after/district.jpg) | 3,234 → 366 | 349,272 → 48,312 |
| Highway | [Day](facades/before/road.jpg) | [Day](facades/after/road.jpg) | 2,136 → 954 | 230,688 → 125,928 |
| Occupied rooms | [Night](facades/before/night.jpg) | [Night](facades/after/night.jpg) | 3,234 → 366 | 349,272 → 48,312 |
