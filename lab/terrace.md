# Inside Solstice Café

The baseline is the previous Golden Hour build. Both passes use the same camera and clock presets from the game in headless Chromium with software WebGL. Draws and triangles are per sampled frame including shadow passes, so camera position, actor phase and quality tier matter. The relative load of texture samples and fragment shaders is outside this count. These numbers do not predict a laptop frame rate.

The single-file game grew from 35,842,326 to 35,901,931 bytes. Its new main script costs another 21.53 kB gzipped. The player keeps the high-detail rig. Character meshes, clothing and interior detail fall back at distance. Close counter views may need additional draw calls for the metal, pastry, glass, label and wood surfaces.

| View | Draws before | Draws after | Triangles before | Triangles after | Change |
|---|---:|---:|---:|---:|---:|
| creekHost | 137 | 143 | 678,113 | 494,029 | -27.1% |
| creekCounter | 102 | 112 | 688,098 | 515,972 | -25.0% |
| creekPatio | 105 | 110 | 622,851 | 455,300 | -26.9% |
| creekWalk | 201 | 174 | 683,894 | 503,538 | -26.4% |
| sfCounter | 135 | 142 | 809,136 | 483,372 | -40.3% |
| smHost | 109 | 113 | 813,848 | 591,566 | -27.3% |
| creekServe | 133 | 101 | 620,651 | 491,329 | -20.8% |
| creekCafe | 218 | 200 | 701,324 | 522,600 | -25.5% |
| creekStreet | 289 | 208 | 803,868 | 545,776 | -32.1% |
| creekGold | 289 | 250 | 803,868 | 546,280 | -32.0% |
| creekNight | 270 | 250 | 725,580 | 546,280 | -24.7% |
| smStreet | 294 | 271 | 808,597 | 606,279 | -25.0% |
| sfStreet | 220 | 197 | 669,992 | 417,788 | -37.6% |
| creekCross | 246 | 212 | 700,518 | 518,830 | -25.9% |

## Reproduce

Save one capture directory per build. Use the same camera harness in both builds and keep the shot order fixed for actors that move between shots. The original baseline includes an independent service capture and the previous street captures. Walkers can be at slightly different points on their route in those views.

```sh
node art/light-view.mjs dist/after creekHost creekCounter creekPatio creekWalk sfCounter smHost creekServe creekCafe creekStreet creekGold creekNight smStreet sfStreet creekCross
python3 art/pier-review.py dist/before dist/after dist/closeup.html art/closeup.json
node art/district-review.mjs dist/after dist/districts.html
```

Run `node lab/crowd.mjs` for mesh reuse and distance thresholds. Run `npm run lab:builder` for data-only fixtures, planter clearance, a walk through each shop, coffee service and the drive into town. Check plate glass, hand contact and posture at the counter with the in-game camera. The grip uses analytical inverse kinematics, with no dynamic finger collisions. Cup pickup by the player still uses the inventory. The walls, staffing, vegetation and details of the restaurants are fictional.
