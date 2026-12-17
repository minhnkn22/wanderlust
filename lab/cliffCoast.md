# Wave-cut shore

[Survey provenance](cliffSurvey.md) covers the West Cliff Drive source and licence. This layer takes local east and south coordinates in metres, the north-side terrain cap and its grade, 13 mapped sand polygons and the coastal polyline. The water, foam and riders use the game's seconds. The clock and night factor come from the driving scene.

## How to reuse it

* Pass a compiled site and a local parent group to [cliffCoast](../src/cliffCoast.js). Its update function takes local X, Z, elapsed seconds and the night factor. A terrain cap, if present in the group's user data, clips the east and west ends against neighbouring strands. The lip samples the shared triangle surface slightly inland.
* Trace coastal points east to west so the sea lies to the left when travelling along the route. The default signed distance raster places the ocean south of the coast. A north-facing survey sets seaSide to 1 as in [Pacific Grove](bayCoast.md). Curves, inlets and folded capes can cross a column several times. For a different compass orientation rotate into this regional frame first. Supply local sand rings in beaches. Azimuth and the widths in archProfile are in radians and metres respectively. Point locations for breaks come from the survey's surf keys and points list.
* The [foam grid](../src/cliffBreak.js) reuses the water renderer's cove texture with 0.5 m distance units and 2.5 m spacing. The signed field is negative inland. The CPU survey function uses the opposite convention. The image is generated at first approach and cached, 1,010,464 bytes with this coastline. Reduced graphics retain the simpler open-water fallback. Both modes keep the larger rolling breaks via the same section and clock used by the surfer pose.
* The sea arch uses the [El Matador mesh](../src/parkArt.js) with a different cross section and the mapped footprint and central elevation. The local X dimension follows the stack's long axis. The crest hosts silhouetted seabirds in full detail. The topography outside the road survey, tidal spray, beach width, wave periods, lower strata, access restrictions, arch opening and birds are artistic estimates. The coves are scenery below the bluff. This layer does not provide walkable sand or a swimming model.

## References and assets

The [2025 beach photograph](https://commons.wikimedia.org/wiki/File:2025-08-11_16_34_37_The_beach_and_the_last_remaining_natural_bridge_at_Natural_Bridges_State_Beach_in_Santa_Cruz,_Santa_Cruz_County,_California.jpg) and [closer arch view](https://commons.wikimedia.org/wiki/File:2025-08-11_15_22_42_The_last_remaining_natural_bridge_at_Natural_Bridges_State_Beach_in_Santa_Cruz,_Santa_Cruz_County,_California.jpg) informed the broad slab, asymmetric lower opening and pale roosting ledge. The [Steamer Lane view](https://commons.wikimedia.org/wiki/File:Steamer_Lane_11-08-09.jpg) informed the dark teal faces and broken crests. These photographs are reference only. The game contains no copies of them.

Existing CC0 Poly Haven Aerial Rocks 02, Coast Sand 02 and Coast Land Rocks 04 are credited in [DATA.md](../DATA.md). Coastal scans use the existing headlands loader and normalized metre-scale instancing. Three.js indexed geometry, the shared material, baked spindrift texture and weather-driven ocean already provide the required functionality. The project needs no third-party dependency, texture or model download for this addition. The terrain blades, extra wave surfaces and mist quads are original procedural work.

## Test and cost

Run `node lab/cliffCoast.mjs` to compare 2,198 grid control locations against the survey, reverse a folded coastline fixture and translate both wave systems. Set `REVIEW=lab/cliffViews` to additionally run the isolated browser test. It checks the two detail settings, finite vertices, the measured stack bounds, five fixed views and WebGL errors. The isolated views include sky, ocean and the new coastal layer. They omit the ground cap and inland scenery to make shoreline inspection possible. The game-level gallery is the reference for normal play.

| Entire generated layer | Unique vertex and index bytes excluding shared scans | Triangles including all reef instances before culling |
| --- | ---: | ---: |
| Reduced | 1,790,236 | 343,858 |
| Full | 7,202,504 | 853,074 |

The renderer culls groups by view and range. The cost of all generated meshes is an upper bound. Software-rendered captures do not establish a laptop frame rate.

### Water precision

The [shared breaker shader](../src/breakers.js) now takes screen-space derivatives of the displaced plane before adding the large map translation. Subtracting neighbouring positions after translation could erase centimetre differences, yielding a zero gradient, an invalid normal and black flecks. The new calculation leaves wave height, coast position, textures, lighting and waterline untouched.

The browser test swaps the old derivative back into the shader for a single frame. It renders both variants with the same water, lighting and camera, hides the scenery and reads back RGB samples directly. On Chromium software WebGL 2 with an intentionally low, downward-looking camera at 960 × 550, the results were as follows.

| View | Fully black pixels before | After | Mean absolute channel change on other pixels, 0–255 |
| --- | ---: | ---: | ---: |
| Natural Bridges | 20,542 | 0 | 3.51 |
| Pismo Beach | 48,397 | 0 | 0.81 |
| Malibu | 0 | 0 | 0.027 |

All three recorded zero WebGL errors. These are diagnostic water-only frames. Other viewing angles, especially from the road, can show a different incidence of black pixels.
