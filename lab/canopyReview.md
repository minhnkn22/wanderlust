# Pacific foliage

## Reference and location

I compared the local guide photos for Santa Monica, Malibu, Point Dume, Bixby and Big Sur, plus the pier exterior references. See DATA.md for the existing guide and vegetation credits. The important cues were separated palm crowns above low buildings, a darker broken canopy over the Malibu slope, lower clumps on exposed bluffs and heavier evergreens in sheltered gullies. The guide photos establish the broad pattern. They do not identify individual species or every tree.

The highway still uses its survey frames, Malibu LiDAR crown points, aerial tint cells and Big Sur woodland mask. Street trees still use compiled district anchors. Fan and feather palm species, dry outer fronds, shade and understory are visual interpretations. They have no new collisions and do not change the authoritative street furniture or walking routes.

## Reusable art and cost

- The indexed palm generator in `src/palms.js` uses local metres, XZ ground and Y up. `palmForm` in `src/canopyRecipe.js` generates one portable crown from a stem height and existing seed stream. The 66 draws are deliberate. Moving the tree, replacing its frond mesh or changing the LOD should never shift neighboring props in that same stream. Both silhouettes share the existing CC0 Poly Haven bark and a new, original 1024 × 1024 canvas plate in `src/palmAtlas.js`. The prior 512 × 1024 plate grew by 2.67 MiB including mipmaps. No new image download.
- A palm used to submit 1,048 triangles and 3,144 vertices. The new range is 704–832 triangles and 597–693 indexed vertices. Two shared draws per planted group still cover bark and all leaves. Mean over 300 deterministic palms in the pure test is 745 triangles and 628 vertices.
- The existing CC0 chaparral atlas supplies both street and hillside vegetation. The six measured plate foot centers are in local UV. Crossings are anchored at the same root. Large broadleaf trees now use 12 triangles each for a curved crown, up from six. Short-range fields and low plants retain the four- or six-triangle path. Two original 512 × 512 procedural conifer elevations share the same total texel budget as the two former procedural brush and pine plates. Conifers still cost six triangles. Distant forests use cutouts and can repeat at close range.
- `grove` accepts an optional terrain sampler in the same XZ frame. Grounded natural clusters can offset and spread within two metres while rejecting underwater or steep positions. The ridge brush uses the same 5 m candidate grid at both terrain resolutions, with mean acceptance of roughly 31% close to the road and 10% near 345 m in the test fixtures. More occupied patches add geometry and CPU ground samples. Additional verge tufts share one short-range draw per occupied road block. All new foliage uses existing simulation seconds and weather, with a subtle transmission term based on the directional light.
- No new vendor code, license or network dependency. The procedural plates are generated at startup from checked-in functions. The original palm, character and traffic collision systems are unchanged. Wind motion is visual and contact shadows can differ slightly from individual moving tips.

## Evidence

[Full game before](canopy/baseline.webp) shows Malibu at 14,784 m and 16,464 m, the Bixby approach and arch, and Santa Monica Hill and Berkeley views. At 864 × 486, the initial captures used 478 / 2,435,393 and 365 / 1,706,715 draws / triangles in Malibu, 284 / 784,176 and 269 / 648,144 at Bixby, and 375 / 1,887,029 and 379 / 1,620,110 on Hill and Berkeley. These are total frame baselines.

[Isolated new assets](canopy/silhouettes.webp) use fixed lighting and a plain backdrop so gaps, broad crossings and repeated silhouettes remain visible. Four palms submitted 3,072 triangles across two meshes. Four taller street trees and 76 small plants submitted 434 triangles in one mesh. Four conifers submitted 24 in one mesh. All four views returned zero WebGL errors in Chromium SwiftShader. This check does not establish laptop frame rate. Use the integrated production captures for final scene comparisons, including the concurrently changed ground, buildings and lighting.

From the project directory run the following for a repeatable check. The image directories must exist before running. The final two commands run separate full-game route and street comparisons.

```sh
node lab/canopy.test.mjs
REVIEW=/tmp node lab/canopyReview.mjs
FRAME_W=864 FRAME_H=486 REVIEW=/tmp MILES=14784,16464,road,arch node lab/north.mjs
FRAME_W=864 FRAME_H=486 REVIEW=/tmp AVENUES=1 node lab/north.mjs
```
