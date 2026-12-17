# Santa Cruz Wharf and Main Beach

The [site pack](../src/builder/cruzWaterfront.json) uses the same layout, walk, seats, vendors, pier and casting rules as [Pismo](pismoResearch.md). Three options let this second site take a different shape. The downtown link follows a chain of streets with a shared grade. The promenade branches to a separate amusement area. The deck profile varies its width and centre line at measured distances from the entrance. A future place using these features can supply another pack and register it in [the adapter](../src/waterfronts.js).

## How to reconstruct the control points

Use [get.py](../geodata/get.py) to read cached zoom 14 tiles from [OpenFreeMap](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2638/6379.pbf), © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. For each tile in columns 2638–2639 and rows 6378–6379, decode with Y increasing south. Translate by 4096 units per tile relative to 2638/6379 and remove duplicate features in the tile margins.

The Laurel Street and California Street junction is at (233, −345) in this frame. Subtract that pair, multiply by 0.477148585 metres per unit and add the game's cruz-30 junction position (−322700.16, −328127.26). Positive X points east and positive Z points south. Local angles use the game's worldAt and localAt functions. All positions are estimates from generalized map features.

| Map source | Derived position or dimension |
|---|---|
| Transportation and street names | Laurel Street to Pacific Avenue, Front Street and Second Street. A short authored spur joins the plaza. 1,605 m from the junction to plaza approach. |
| Pier polygon | Midpoint of entrance (2380, 1158.5). Offset (+1,024.44, +717.39) m from junction. Deck angle 0.868 rad. |
| Pier terminal | Approximate midpoint (3470, 2248) projects to (−60.5, 732.9) m in deck coordinates. The final game section ends at (−59, 733) m. The latter number is distance along the original axis. |
| Points of interest | Woodie's Cafe near (−12, 404) and Olitas near (−13, 593) in deck metres anchor the two fictional food windows. A row of stores and restaurants extends down the negative X side. Fishing charters sit opposite near (+15, 464). |
| Amusement park footprint | Land use and POI layers give an approximately 692 by 72 m strip at 0.166 rad, centred at (590, 82) m in promenade coordinates. |
| Ride landmarks | Giant Dipper at (3895, 639) maps to (+164, −1) m from park centre, Looff Carousel (3484, 716) to (−36, +3) m and Undertow (3370, 728) to (−90, −1) m. |
| Ocean and river | Simplified water polygon and San Lorenzo River waterway in promenade coordinates. Interpolate the waterline between samples. |

The [Boardwalk photo by Matt314](https://commons.wikimedia.org/wiki/File:Santa_Cruz%2C_California_-_Boardwalk_%28cropped%29.jpg) in [the journey gallery](../src/assets/journey/cruz.webp) shows the white coaster frame, broad sand, scattered people, trees and hills behind the rides. Attribution and CC BY-SA 3.0 terms are in [the existing photo catalog](../src/builder/pacificPhotos.json). No new runtime downloads, textures or external dependencies.

## Assumptions and limitations

The downtown link is a pedestrian route after curb parking. Street trees, lamps, palms, flower beds and hydrants come from [the regional street recipe](../src/blockLandscape.js). A paved setback outside the walking corridor carries the furnishings. Crosswalks, overhead blade signs and the paving rhythm are inferred. The existing block graph gets the player to Laurel and California. The extensions and pier do not simulate a drivable wharf or all downtown intersections. Surface widths, slope, 5.75 m deck elevation, plaza outline, planting, amenities, fictional signage, street frontage and eight decorative fish house or shop exteriors are authored approximations. The two food windows have service interactions. The promenade uses separate walk-in venues. The deck follows a simplified mapped outline. It does not establish current post-storm opening status, repairs, exact pier length or tide level.

## Checks

Run `node lab/cruzWaterfront.mjs` from the project root. It checks the street handoff at the observed approach location and in three parallel paths. It walks both ways between each pair of three destinations and repeats after moving and rotating the site. The six paths total 63,396 samples in each layout. Additional tests check the rides, beach ramps, land under the wharf, clearances beside the halls and agreement between rendered floors and grade. A fixed camera at deck (0, 1.65, 360) looking at (−7, 1.65, 394) must see a storefront while the centre walking lane stays unobstructed. Asset loads are stubbed for the Node ray tests.

| Downtown link and public pier only | Meshes | Triangles | Vertex and index bytes |
|---|---:|---:|---:|
| Reduced detail | 8 | 46,486 | 5,500,104 |
| Full detail | 8 | 103,296 | 11,680,608 |

Counts exclude independent scenery, venues, crowds, ride geometry and the rest of the district. They measure generated geometry and do not predict frame rate. The place data is approximately 7.3 kB of uncompressed JSON. Recheck Pismo, both commercial windows and the moved fixture with `node lab/waterfronts.mjs`. Run `node lab/publicWharf.mjs` for the procedural diamond layout and straight pier regression.
