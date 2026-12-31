# California route comparisons

## Playable through-drive reference views

Use the [coast run log](../../records/runs/california-through/README.md) for the current Godot browser game. The same driver's view at Malibu is captured [before](../../records/runs/california-through/malibu-before.jpg) and [after](../../records/runs/california-through/malibu-still.jpg) adding the registered ground and parking survey. Cameras are in [views.json](../../places/bixby/sources/through/malibu_landing/views.json). Keep origin changes, streaming transitions and the cost of the first view separate from ordinary driving intervals. The older Three.js benchmarks follow.

[Open the gallery](../../dist/benchmarks.html) after a build. Use the divider to compare two game captures, then enlarge either the game or a photograph. The 95 paired viewpoints include 32 photographs from the [source ledger](photos.json). Photographs vary in lens, direction, date and tide. Review the [original camera notes](photoNotes.md), [highway photo locations](highwayPhotos.md) and [town photo locations](townPhotos.md) before interpreting distance, colour or scale. The **Walk the pier**, **Drive this mile** and **Visit district** links select playable starts near the camera. An elevated inspection view across a canyon need not be a reachable spot on the ground.

[Six West Cliff views](../westCliff.md) compare against the previous waterfront build, with the same camera positions. These are game comparisons. Links to real reference photos are in the individual coastal studies. To check the new offline menu after building, run `WESTCLIFF=drive node lab/benchmarks/portable.mjs cliffRoad`.

## From three studies to a full drive

The original 13 camera pairs cover the Malibu, Big Sur and Santa Monica studies. The next 25 use the version immediately before the drive-wide pass as their baseline. The next 11 show the street pass against the preceding highway build. The eight [neighborhood views](../townBlocks.md) now compare the connected streets before and after the window and planting changes. Ten new frames cover three [walk-in cafés](../coffeehouses.md) and residential details. The nine [Pismo Beach views](../waterfronts.md) compare the walk from Cypress to the ocean against the café build. Use **Visit the pier** for the playable plaza. Use **Drive this street** or **Visit café** for a nearby playable start. The earlier interior views can show the inside of an empty building shell. Those camera positions were unreachable before. Earlier views keep their original baselines. The station-sorted viewer labels its road anchor separately from the offset camera. Read the photo angle and attribution alongside the comparison. The GPS position of a photograph can differ from the road anchor. Neither guarantees a matching view.

[Landscape coverage and baking](../ranges.md) · [five local survey windows](../bluffs.md) · [regional vegetation](../woodland.md) · [farm beds](../farmBeds.md) · [road finish](../roadFinish.md) · [town street fronts](../roadFronts.md) · [crossings, storefronts and road access](../townBlocks.md)

After building, use `node lab/benchmarks/portable.mjs valley` for a standalone drive with secondary requests denied. It also accepts any route camera key. To check the deployed game and same-origin comparison transfer use `BUILD_URL=http://127.0.0.1:3000/ node lab/compareDrive.mjs`.

## What carries over to another mile

| Study | Evidence and transfer | Still authored or inferred |
| --- | --- | --- |
| Malibu Pier and Carbon Beach | [Pier kit](../pierStudy.md), mapped axis, timber frame, gallery, lantern roofs, rail, stall and sign pieces. Walking and service positions use the original local deck coordinates. | The blue sign, pavilion arrangement and restaurant are local. The game uses its own vendors. The Carbon Beach references establish regional street character only. |
| Bixby and Rocky Creek | [Elevation and aerial cues](../relief.md), [open-spandrel bridges](../arches.md), exposed granite, beach and scrub. Use local grid origins, channel centre, main span and measured or estimated tower sections. | Curvature and total deck length fit the game road. Shoulder fill and the timber lookout preserve access. The measured DEM does not locate each rock, shrub or guardrail. |
| Santa Monica | [Street elevations](../frontages.md), block-level cycle paint, posts, curb edges, local road tangent and district recipe. The street system also serves San Francisco and Cross Creek. | The five Ocean Avenue bike lane segments use mapped road widths plus estimated offsets and breaks. Background businesses are scenery. The photographs do not establish every storefront identity. |
| All three | [Canopy profiles and plant placement](../canopyReview.md), wind, leaf transmission, surveyed skyline shading, sun and contact shade. | Lighting and species are interpretations. A distant tree card does not provide close inspection detail. |

## Procedure

1. Add the region's verifiable geometry and sources to its data pack. Keep the road, terrain contact, services and origin shared with play. Rebuild surveys following the linked recipe. Check the region boundaries and the junction with the older mesh.
2. Add a stable key to views.json and a labelled entry to the notes in gallery.mjs. A row contains space, station in metres or [district X, Z, heading], eye, target, hour, vertical field of view and optional weather index and player distance behind the camera in metres. Angles in a district are radians and FOV is degrees. In the road or district frame X is right, Y is height and negative Z looks ahead. Pier cameras instead use the deck axes with positive Z seaward. For street shots place the player 8 m behind the camera so shop detail, parked vehicles and local walkers stream on both sides of the comparison. In tight rooms and garden studies the player is 0.45 m behind the lens and the avatar and personal vehicle are hidden for both captures.
3. Add each reusable photograph to photos.json. Keep its creator, original file page, licence and caption. Link only the photographs that establish something relevant for this camera. Record uncertainty. No source imagery is baked into the game by the gallery.
4. Capture the same views from an earlier checkout and from the work under review. The source checkout needs its dependencies installed. The test driver runs a private Vite server with a fixed random seed, advances the game and places the camera. It uses high graphics, a 1280 × 720 viewport and a fixed time of day. Input density is zero. Small animation, asset arrival and foliage differences are possible. Camera metadata, size, game time and GL status are checked before any pair is included.

```sh
GAME_SOURCE=/path/to/earlier REVIEW=lab/benchmarks/previous node lab/benchmarks/capture.mjs pier bixby ocean
npm run lab:capture -- pier bixby ocean
npm run lab:benchmarks
npm run lab:check
npm run lab:gallery
node lab/benchmarks/browse.mjs
```

Omit view names to capture all configured cameras. Use REVIEW to keep trials outside the accepted set. Never overwrite the previous set with current captures to fill a missing comparison. A fresh build also generates the gallery. The gallery test uses Playwright with all secondary requests disabled by default. To check the deployed location use BUILD_URL pointing at its local HTTP root. The review page has no production game imports.

## Costs and checks

At 1280 × 720, the following are single-frame WebGL submissions across render passes. They include shadows. They are useful for comparing work and do not predict laptop frame rates.

| Camera | Earlier calls | Current calls | Earlier triangles | Current triangles |
| --- | ---: | ---: | ---: | ---: |
| Pier deck on foot | 238 | 311 | 888,389 | 1,220,112 |
| Bixby turnout | 278 | 272 | 659,458 | 980,702 |
| Bridge approach | 242 | 334 | 783,672 | 1,331,224 |
| Ocean Avenue | 311 | 390 | 1,609,660 | 1,777,024 |
| Carbon Beach | 512 | 574 | 2,646,547 | 2,991,620 |
| Inland grade | 447 | 352 | 1,417,892 | 1,374,044 |
| Gaviota Pass | 436 | 363 | 1,429,670 | 1,315,246 |
| Big Sur at dusk | 406 | 413 | 1,132,215 | 1,201,385 |
| Garrapata headland | 308 | 392 | 1,007,076 | 1,217,592 |
| Salinas Valley fields | 231 | 323 | 992,476 | 1,281,920 |
| Point Lobos | 429 | 438 | 1,269,814 | 1,383,102 |
| Lompoc at East Ocean Avenue | 436 | 470 | 1,381,160 | 1,452,144 |
| Approaching H Street | 281 | 424 | 1,110,532 | 1,424,251 |
| Looking south down H Street | 364 | 414 | 1,345,592 | 1,461,996 |
| Lompoc from above | 350 | 498 | 1,087,810 | 1,373,589 |
| Northwest corner of H and Ocean | 274 | 367 | 852,004 | 1,126,971 |
| H Street at dusk | 211 | 299 | 752,014 | 864,940 |
| Guadalupe and 10th | 317 | 455 | 1,267,196 | 1,412,036 |
| Dolliver and San Luis | 343 | 442 | 1,353,958 | 1,317,361 |
| Oxnard and Robert | 276 | 377 | 1,280,488 | 1,357,727 |
| Mission and Otis | 276 | 473 | 1,009,999 | 1,267,215 |
| 19th and Rivera | 294 | 347 | 942,608 | 1,026,085 |
| West Ocean beyond H Street | 242 | 261 | 714,557 | 732,407 |
| Old Town grid | 335 | 370 | 808,234 | 852,555 |
| South H toward Cypress | 266 | 292 | 856,155 | 968,581 |
| Last light on West Ocean | 438 | 474 | 1,205,063 | 1,242,652 |
| Pomeroy toward Price | 388 | 425 | 1,278,608 | 1,335,939 |
| 10th toward Guadalupe | 315 | 333 | 1,030,276 | 1,053,488 |
| Ambrosia toward West Robert | 345 | 372 | 1,263,625 | 1,298,649 |
| Walnut Avenue | 184 | 191 | 480,180 | 486,295 |
| Paloma on South H | 184 | 273 | 461,785 | 658,167 |
| Paloma at the door | 276 | 388 | 787,299 | 1,087,651 |
| Paloma looking out | 379 | 448 | 996,559 | 1,172,103 |
| Saltline on Pomeroy | 231 | 353 | 753,974 | 945,720 |
| Saltline at the door | 287 | 400 | 860,244 | 1,144,583 |
| Canopy on Highland | 129 | 196 | 554,977 | 727,746 |
| Canopy at dusk | 120 | 167 | 266,384 | 367,120 |
| Ocean View Avenue | 219 | 229 | 580,363 | 587,836 |
| Van Ness Avenue | 186 | 209 | 511,792 | 539,827 |
| Price Street | 182 | 203 | 635,806 | 654,484 |
| Cypress and Pomeroy | 147 | 325 | 314,397 | 837,892 |
| Pedestrian approach | 116 | 253 | 286,805 | 813,149 |
| Pismo Beach letters | 87 | 143 | 223,012 | 318,819 |
| First fishing diamond | 86 | 184 | 204,687 | 518,264 |
| Sundown trailer | 145 | 323 | 278,746 | 763,449 |
| Lunch parasols | 169 | 334 | 319,123 | 793,060 |
| Lines at the rail | 73 | 116 | 193,660 | 381,008 |
| Second platform at dusk | 69 | 84 | 160,688 | 214,177 |
| Sand and piles at sunset | 74 | 77 | 195,700 | 210,642 |

High and full Auto use two sun maps of 1,792 × 1,792 each across 166 m. This uses 6.42 million depth texels versus 6.55 million in the former single 2,560 map. Drawing some objects twice increases geometry cost. Economy, reduced Auto and smaller texture limits use the existing 128 m light. At zero sun intensity the current map stays dormant. Test on a real laptop in daylight, overcast and rain, including a turn and the first approach to the bridge, before choosing a hardware frame budget.

The standalone game is 68,965,190 bytes, previously 68,846,355. The separate gallery is 65,737,797 bytes. The original two local terrain packs account for 238,301 bytes and the next five for 655,091. The distant compressed landscape and index add 1,477,155 bytes before base64. The gallery is outside the gameplay download. The [bridge report](../relief.md) and [bluff report](../bluffs.md) measure conversion loss before road grading. Compare sightlines and grades independently of those metrics.

### Santa Monica Pier

The four fixed views are smDeck at the trail marker, smCustard across the promenade, smPark looking through the entrance and smWheel looking out under the coaster. Compare the mapped positions first, then material and sight lines. The ride and food stand photos establish visual references rather than camera matches. The sign and gate have original art. The previous build's generic buildings obscured the park from the deck. Keep the camera positions fixed when adding new kiosks. Run `node lab/cityPier.mjs` to catch blocked viewpoints, then `node lab/benchmarks/capture.mjs smWheel smPark smDeck smCustard`. Compare current/*.json against previous/*.json for draw call and triangle counts. The new crowds and detailed counters increase both. Those numbers do not establish laptop frame rates.
