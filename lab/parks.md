# The California Dream

The regular opening stays in Santa Monica. The shortcut `?california` starts on Highway 1 at metre 18,450 and targets the Point Dume access at metre 31,581. Use **T → Explore the coast** to choose the next leg. Each stop has a short driving approach at `?vista=ID` and a late-afternoon visit on foot at `?trail=ID`. The latter leaves the car at the access bay. On arrival, G returns to the car. Selecting **Drive here** for another stop hands the return walk over to the driving pilot.

| ID | Station in m | From gate in m | Activity |
| --- | ---: | ---: | --- |
| dume | 31581 | 2440 | Cycle along Westward Beach Road, dismount and walk to the headland |
| zuma | 32841 | 96 | Follow the beach access and look for dolphins |
| matador | 37763 | 223 | Descend to the sand, frame the sea arch and photograph the surf |
| mugu | 56381 | 66 | Hike to the rock overlook |
| ventura | 90450 | 35 | Check in at the inn entrance with E for eight hours of sleep |

The path-length column starts beyond the parking apron. Board from the driver’s door with F. Manual control remains available. G toggles the on-foot guide. The reserves use the normal world clock at the pullout and 28% of its rate out on the paths. That change applies to energy, thirst and hunger too. It keeps the bike ride from consuming an entire day’s supplies. The inn is a free stay. The existing hotel rules restore energy, with breakfast for wake-ups from 6 am until 11 am.

## Method and limits

The terrain bake uses the same highway reference as the road. The OpenStreetMap shoreline mask and Terrarium DEM are sampled into local grids. Each route has a graded corridor, then a blend into the surveyed relief. Terrain triangles are shared with foot contact. The HUD raster uses the same signed distance field. The player, parked vehicle and trail remain in the highway world. A separate road station anchors the trip during excursions. The phone keeps a dotted route to the access point. The daylight and surf shaders use the local sea level and camera height. Surf volume follows the signed distance to the surveyed coast.

Westward Beach Road uses two named line fragments in the current OpenFreeMap extract. For the preserve and Matador, paths are interpolations through selected map points. Overlooks, rock forms and the inn are authored interpretations. The Ventura access references a waterfront hotel site, with a shorter in-game walk to a fictional exterior. The inn does not include a modeled guest room. The paths are bounded near the water. Swimming and surfing are still features of the earlier Malibu beaches. The bike borrows the existing street gear. The shoreline, trail and park recipes can be used again with another geographic and chapter record. They do not automatically reconstruct every nearby building.

## Reproduce

After installing dependencies and restoring the development driver asset as described in README.md, run these commands from the project root.

```sh
node lab/parks.mjs
npm run lab:parks
REVIEW=lab/gold GOLD=matador,mugu,dume,zuma,ventura node lab/north.mjs
REVIEW=lab/gold GOLD=zuma LINK=1 node lab/north.mjs
LOGIC_ONLY=1 npm test
npm run build
node lab/chapterReview.mjs
```

The pure checks move and rotate a fixture, reverse the registry, verify the sampled trail against the coastline and check the railing and lodging footprints. Browser logic tests simulate 100 ms steps with presentation disabled between requested renders. The bay test drives from north of the pier to Point Dume and starts each remaining approach 285 metres before the bay. The link test starts on foot at Zuma, chooses El Matador in the menu, returns to the car, drives, parks and follows the trail. Individual trail tests check both directions, and the inn test starts at low energy.

## Realism Lab

The gallery compares views at the same world X,Z, heading, pitch and time. Eye height follows the available ground in each build. Old captures are frozen from the previous build before the bake. Chromium software WebGL 2, 1200 × 760, late afternoon. Counters include shadow and other passes. The values describe scene costs and are not laptop frame rates.

| View | Submissions | Triangles | GL error |
| --- | ---: | ---: | ---: |
| El Matador before | 87 | 321168 | 0 |
| El Matador | 126 | 702560 | 0 |
| Point Dume before | 34 | 286162 | 0 |
| Point Dume | 78 | 800629 | 0 |
| Mugu | 100 | 775864 | 0 |
| Zuma | 116 | 693558 | 0 |
| Ventura | 75 | 463690 | 0 |

The portable edition went from 55,007,243 to 56,853,949 bytes. The browser entry JS is 48,939,275 bytes, roughly 31.2 MB with gzip. The optional WebGPU probe could not acquire a working adapter on this host. The game runs on the existing Three.js WebGL 2 renderer.
