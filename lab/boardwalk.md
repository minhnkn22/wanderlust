# Boardwalk · Studio and neighborhood trade

The same cameras and time settings from the Terrace game and Boardwalk were recorded in headless Chromium with software WebGL. These are individual sampled frames including shadows. Actor phase and level of detail affect the totals. Three views have matched baselines. Follow the links to compare them. No claims about laptop frame rate are implied.

| View | Draws | Triangles |
|---|---:|---:|
| Cross Creek crossing [before](boardwalk/base-creekCross.webp) / [after](boardwalk/after-creekCross.webp) | 228 → 253 | 568,236 → 515,208 |
| Café walk [before](boardwalk/base-creekWalk.webp) / [after](boardwalk/after-creekWalk.webp) | 183 → 196 | 551,454 → 491,060 |
| Santa Monica street [before](boardwalk/base-smStreet.webp) / [after](boardwalk/after-smStreet.webp) | 271 → 294 | 606,279 → 617,657 |
| [Delivery](boardwalk/after-creekDelivery.webp) | 220 | 565,503 |
| [Canyon Court](boardwalk/after-creekMall.webp) | 145 | 435,094 |
| [Ocean Arcade](boardwalk/after-smMall.webp) | 140 | 454,528 |
| [Marlin](boardwalk/after-creekBarber.webp) | 167 | 466,345 |
| [Juniper](boardwalk/after-smBoutique.webp) | 138 | 499,651 |
| [Off Duty](boardwalk/after-smOutlet.webp) | 174 | 485,361 |

The self-contained file grew from 35,901,931 to 35,922,615 bytes. Vite reports 25,395.59 kB for the gzipped main bundle, up 8.59 kB. The storefronts and crossing add draw calls. The geometry change varies with the view, including replacement of imported building blocks. All nine new captures returned GL error zero.

Run `node art/light-view.mjs /tmp/boardwalk creekDelivery creekMall smMall creekBarber smBoutique smOutlet creekCross creekWalk smStreet` for the district captures. Run `node lab/livelihood.mjs` for controller and price tests. `node lab/districts.mjs` checks all 15 counters, including paid changes, cancellation, ownership, save restoration, delivery and selected fast travel. Studio captures show [identity](boardwalk/studio.webp), [clothes](boardwalk/clothes.webp) and [a fitting](boardwalk/fitting.webp).

The two malls share three bays and differ in names, colors, canopy, street setting and staff. These are fictional businesses with decorative inventory. Hair appointments and purchases apply a live preview after confirmation. The player still uses one underlying skeleton and four face atlases. Build adjustments reshape the walking rig and studio model. The seated driver and first-person sleeves retain their earlier cuts. The crossing runs one alternating walker at a marked location and controls the two directions of local through traffic. There is no general pedestrian pathfinding or turning traffic on the side roads.
