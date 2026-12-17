# Coast terrain and materials

The same ground shader now handles the surveyed route, the denser Malibu and Big Sur sections, and each reserve. A visually sharp seam in a rock has no physical collision shape of its own.

## Joining two surveys

The Big Sur detail pack previously flattened its endpoints to sea level. Near Monterey this put the road below the bluff and hid the ocean. The two surveys now blend absolute road elevations over 540 m at each end before the shared 6.7% grade limit. The road and contact code sample one profile. The northern join at 507,200 m is now about 39 m above the game datum. This is a survey estimate, not a measured road-deck height. Ground tiles carry both source atlas coordinates so the camera can cross the boundary without swapping the underlying imagery. Low offshore samples use the submerged seabed correction throughout the transition.

## Evidence and interpretation

* The altitude sources, USGS colour surveys, CC0 Poly Haven materials and road mapping remain in [the source register](../DATA.md). Keep the original tide, park, highland and broad-route source precedence. The procedure for rebuilding a new corridor is in [World Builder](../WORLD_BUILDER.md). No remote map requests or new texture assets were added.
* The terrain bindings use the existing OpenStreetMap-derived cover classes from geodata/edges.py. Independent interpolants represent crop presence, moist vegetation versus developed land, and sand versus exposed rock. Unknown cells contribute no class bias. The interpolation smooths boundaries at the coarse cover grid resolution. It cannot identify a single rock, tree, field boundary or geological formation.
* Each survey colour texture supplies the broad colour variation. Retain its atlas coordinates and compare adjacent sectors across the boundary before adjusting local contrast. The near material uses metres along the world X and Z axes, with Y up. The moving 512 m detail grid keeps integer texture repeats across the camera origin shift. This alleviates shimmering as the distance from Santa Monica increases.
* Steep cuts use three principal projections of Aerial Rocks 02, blended by the smoothed surface normal. Aspect, slope, drainage, sediment colour, bedding, soil pockets, scrub density and surface relief are estimates. Tidal sand uses the two existing sand normal maps. The dampness factor follows game weather. Graphic normals perturb lighting independently of the underlying ground mesh.
* Review the matching drive camera at station 479,550 m in dawn light. Look for a cooler exposed cut above the right shoulder and pockets of brush breaking up the hillside. Check farm rows and wooded sections separately, then visit a reserve at eye level. Compare the closest permitted reference photograph with similar illumination, field of view and heading before changing threshold values. Automated coverage checks and the matched game views cannot establish photographic agreement with every mile.

## Repeatable checks

Run from the repository root.

```sh
node lab/miles.mjs
node lab/corridors.mjs
node lab/terrainDetail.mjs
```

The last command writes 800 × 440 Chromium renders in lab/ground/review. TERRAIN_LAB overrides the output directory. The fixtures deliberately isolate one material on the same synthetic triangular contact grid with the same camera and lights on both passes. No photographic resemblance is implied by the geometry. The far-origin example samples the colour atlas over a test slope near X −365,440 m and Z −395,520 m. After the initial pass, a full-strength bump produced visibly noisy dapple. The revised pass limits the gradient, bends the bedding and attenuates fine relief at distance.

| Probe | Previous | Revised | Mean green, dry | Mean green, rain |
| --- | --- | --- | ---: | ---: |
| Steep headland | [before](ground/before/bluff.jpg) | [after](ground/review/bluff.jpg) | 83.6 | 73.7 |
| Beach at eye height | [before](ground/before/shore.jpg) | [after](ground/review/shore.jpg) | 115.8 | 102.1 |
| Far-origin survey | [before](ground/before/survey.jpg) | [after](ground/review/survey.jpg) | 88.4 | 78.0 |

The probe checks real WebGL output by reading the lower central 420 × 158 pixels, testing nonzero contrast, reasonable green channel values and a darker wet surface. Both old and new fixtures draw once with 3,200 triangles. The four-component terrain mask adds 8 bytes per vertex compared with the previous pair. One additional rock sample, normal and derivative math increase fragment work. The shared shader source is approximately 6.3 kB before bundling. This is a software-rendering check only. Measure integrated laptop GPU performance separately before increasing detail.
