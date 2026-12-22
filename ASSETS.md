# Free assets for Malibu One

## Roadside forecourts

The [station finish](src/forecourt.js) reuses the inlined CC0 Poly Haven Brushed Concrete by Dimitrios Savva and Dario Barresi and Asphalt 02 by Rob Tuytel. [Source and preparation notes](DATA.md) still apply. Original procedural trim, paint, wear and light use the existing storefront art and batches. Station metres use +Y up, +X inland and +Z along the frontage toward an approaching northbound driver. The concrete repeats every 2.5 m with a station-seeded offset. No new downloads or conversion. See [matched views and costs](docs/malibu-roadside.md).

## San Francisco waterfront

The editable sources for the seafood stand, turntable car, mill, marquee, fountain, slips, kites, wind indicators and brick fort are in [waterfrontKit.js](src/waterfrontKit.js). The steel arch belongs to [span.js](src/span.js). These are original geometry, procedural signs and generated materials. [The place specification](src/builder/wharfWalk.js) supplies landmarks and dimensions in metres. Local X runs along the cable car, Y is up and positive Z faces the counters’ customers. The project’s existing promenade rigs, foliage atlas, lawn texture, benches, licensed guide photos, glow materials and sound cues are reused. See [sources](DATA.md#san-francisco-western-waterfront) and [costs](lab/bayside.md).

## Monterey Peninsula

[Seven-stop drive and park study](lab/monterey.md) records terrain, street survey, mapped trees, 1,262 building footprints, cannery and lighthouse references, hand-built landmarks, wildlife, sound and rendering costs. The Travel banner uses the game's own Ocean View Boulevard camera. The ground reuses the existing grass and gravel maps with an original path and turf mask. No external art downloads or extra runtime libraries are required.

## West Cliff Drive

[Santa Cruz coastal survey and asset studies](lab/westCliff.md) cover the elevation data, 903 building outlines, estimated canopy, surf breaks, wildlife, walkers and original Surfing Museum exterior. The Travel image is a game capture. The scene uses existing scans, foliage atlases, street materials, character rigs and Web Audio. OpenStreetMap-derived geography is available in the build under `geo/` with [notices and sources](DATA.md).

## Town blocks

The [street kit](lab/townBlocks.md) reuses the California road materials, plant scans, car pool, animated people and distance-based geometry. It adds [Microsoft building footprints](lab/townLots.md), mapped [street arms](lab/townStreets.md) and original [shopfronts](lab/blockFaces.md), [sidewalk objects](lab/townWalks.md) and [signal assemblies](lab/junctionCycle.md). The [neighborhood graph](lab/blockNetwork.md) joins selected approaches to the subsequent blocks. [Street planting](lab/blockLandscape.md) uses regional trees, small gardens, ironwork, light fixtures and pavement details with the existing material and light pools. Coordinates in metres follow the registered highway. See [source terms](DATA.md) and retain the full CDLA agreement on redistribution. The six [town photographs](lab/benchmarks/townPhotos.md) load only in the separate comparison gallery.

## Route scenery

Follow [the range atlas recipe](lab/ranges.md) for coordinates, licences, compressed data layout and cost. The [near terrain](lab/bluffs.md), [woodland](lab/woodland.md), [farm](lab/farmBeds.md), [road finish](lab/roadFinish.md) and [building](lab/roadFronts.md) recipes use the same local metre frame. The [roadside photographs](lab/benchmarks/highwayPhotos.md) are reference material in the separate gallery. Each is linked to its caption, source, licence and creator.

## Pacific benchmark kit

Use [the lab guide](lab/benchmarks/README.md) for camera definitions, costs, capture commands and how to author another site. Shared renderers use X,Z metres on the ground and Y up. Source notices and limitations accompany each recipe.

* [Local relief tiles](lab/relief.md) and [open-spandrel arch bridges](lab/arches.md) use separate data for the ground and structure. The original bridge deck owns the drivable surface. The terrain and walker share a mesh.
* [Malibu landing, pavilion and pier parts](lab/pierStudy.md) dress the original service points, seats and walking corridor. [Road-facing elevations](lab/frontages.md) retain the existing business and building footprint IDs.
* [Wind-shaped crowns and understory](lab/canopyReview.md) share the existing bark and scrub scans. Cycle paint, wheel markings, post and curb meshes in src/bikeway.js share the road's tangent. The renderer batches these original pieces in the local district frame. Flexible posts add no collision obstacles. There is no new game image payload for these assets.

## Controlled streets

`src/signalStreet.js` constructs original signal masts, signs, visors, stop bars and crossing displays with Three.js. One unit is one metre, local Y up, the main approach along −Z. The 24 lenses per junction share one instanced mesh. Each pair of walk displays shares a 128 × 96 canvas. Traffic reuses the existing fleet and mesh reductions. The walker, gait, street sign and batch recipes use existing assets under their existing terms. No new external art is required. See [traffic provenance](DATA.md) and [render counts](lab/avenues.md).

## Bush Street and the highway approach

The original procedural twin-bay frontage in `src/bayFront.js` uses the existing metal, timber and glass batches. It faces local −X, Y up, one unit per metre. See DATA.md for the reference and geographic data. The avenue treatment uses the existing palm, chaparral, planter and lamp recipes along the route alignment. Only the nearby corridor and satellite storefronts get the extra sash, trim and shade details. See [the paired views and measured costs](lab/companion.md).

## Northbound additions

The Golden Gate is original procedural geometry under `src/span.js`. The positive local Z axis runs between the anchorages, Y is up, and each unit is one metre. It uses batched steel, a distant ridgeline, beacon points and shoreline props. The mapped parks reuse existing foliage. See DATA.md for map and dimensions sources. Check lab/north.md for render costs.

The Chūō importer consumes PLATEAU LOD1 B3DM with a single Draco mesh, feature IDs and CESIUM_RTC. Run `python geodata/plateau.py` from the project root with geodata/requirements.txt installed. Output is a derived local JSON dataset, with X east, Y up and Z south. This is a data experiment using the shared building recipe. Do not infer public access, shops, street topology, entrances or textures from these roof polygons.

[Project vision](VISION.md) · [License notices for the full game](DATA.md) · [Pinned inputs](art/malibu-one.json)

Reviewed 15 December 2026. The first sourcing pass cost **$0**. The in-game examples below come from downloadable CC0 assets. None of the provider’s marketing images are bundled. There are no runtime API calls to the asset library.

## In this build

| Stable role | Source and creator | What changed |
| --- | --- | --- |
| `pier-deck` | [Wood Planks Grey](https://polyhaven.com/a/wood_planks_grey) by Rob Tuytel | A 1K weathered timber surface replaces the olive veneer. Individual physical planks pick one strip of five and vary grain offset. |
| `pier-seat` | [Painted Wooden Bench](https://polyhaven.com/a/painted_wooden_bench) by Kirill Sannikov | Pairs of 1.16 m seats sit along both sides of the pier. Geometry is shared across 32 placements. |
| `pier-ring` | [Lifebuoy](https://polyhaven.com/a/lifebuoy) by Hank Kaamura | Four weathered rings mounted on the first and last pairs of lamp posts. Decorative. |
| `cafe-pastry` | [Croissant](https://polyhaven.com/a/croissant) by Dario Barresi and Greg Zaal | Eight instances of the scan on Moonbucks’ upper pastry tray. A display prop, currently unavailable to order. |

These are representative props. Their dimensions, placements and appearance do not establish what was installed at the real pier. The project already uses USGS elevation and imagery, OSM-derived features, Poly Haven cliffs and plants, and a Khronos car concept. Check [DATA.md](DATA.md) before sourcing duplicates.

The personal edition also uses CC0 MakeHuman head geometry, four face textures and two hair meshes, plus walking and running data from Carnegie Mellon. See the [driver input register](art/driver-inputs.json) and [credits](DATA.md). The front doors and their trim are original additions to the existing approximate Model Y.

## Fitted wardrobe

`src/assets/wear/` holds the registered hair, garments and shoes for the measured figure. `src/data/wardrobe.json` is the catalog: ID, slot, which generated figure part a piece replaces, vertex and triangle counts, bytes and bounds. Provenance and licences are in [DATA.md](DATA.md) under "Fitted hair, garments and shoes"; inputs and hashes are in `art/wardrobe-inputs.json`; `python3 art/wardrobe.py` rebuilds everything.

- **Scale and frame.** Garments are in pattern space (the units of `art/pattern-rig.json`, Y up, facing +Z, feet at Y 0) with the figure's 65-joint order, four weights per vertex. Hair, teeth and tongue are in head coordinates in the existing cut layout (`headGeometry` in `src/identity.js`).
- **Use.** `wear(skin, { top, bottom, shoes, shirt, dye, skin })` in `src/garb.js` merges the chosen pieces into one skinned mesh and leaves out the figure's own part for each covered slot. `outfits` in the catalog is plain data. Hair is chosen with `userData.cut(style, tint)` on a head; styles 3 to 10 are the new cuts.
- **Cost.** 1.41 MB on disk in 40 files, the largest 91 kB. The 36 files the game loads are 1.33 MB and are inlined like the other character assets, so the bundle grows by roughly 1.8 MB. An outfit is one extra draw call and 8,700 to 12,200 triangles per person; the figure it partly replaces is 16,856. A head carries ten hidden hair meshes and draws one. No level of detail yet.
- **Not wired.** `teeth.bin`, `teeth.webp`, `tongue.bin` and `tongue.webp` are converted for the face work and are not imported by the game.

## Candidates for the next passes

| Source | License checked | Test before adopting |
| --- | --- | --- |
| [MakeHuman and MPFB core assets](https://static.makehumancommunity.org/about/license.html) | CC0 for core art. Code and community add-ons have separate terms. | Body adopted as the measured figure. Hair, garments and shoes adopted from the system assets, Shirts 01 and Pants 01 packs; see the fitted wardrobe below. Next: community skins. Check each file's own header, because several files in the CC0 packs state AGPL3. |
| [Clear Coat Car Paint](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/ClearCoatCarPaint) | CC0, Eric Chadwick | Material reference for a grazing-angle sunset reflection test on the current Model Y. It supplies no vehicle geometry. |
| [Water Bottle](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/WaterBottle) | CC0, Microsoft | Try the same mesh and material at the shelf, in a hand and in a cupholder. Measure scale and grip offset first. |
| [Mandarin Orange](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/MandarinOrange) | CC BY 4.0, initial creation credited to zamdreamer and material to Wayfair / Eric Chadwick | Check close-up snack detail. Bundle attribution, source, license and modifications if adopted. |
| [Fire Hydrant](https://polyhaven.com/a/fire_hydrant) | CC0, Gonçalo Felício | Compare the silhouette and color to California hydrants. Reduce the high-detail model before repeating it near the shops. |
| [Wood Floor Deck](https://polyhaven.com/a/wood_floor_deck) | CC0, Dimitrios Savva | Downloaded and reviewed for this pass. The warm varnished appearance better suits a sheltered terrace. |
| [Beach Parking](https://polyhaven.com/a/beach_parking) | CC0 HDRI, Greg Zaal and Rico Cilliers | Compare overcast sky and reflections at the same hour. Keep distant scenery geographically consistent. |

**Open gaps.** No verified free exact-year Model Y interior and exterior with browser redistribution rights has been selected. Retain the current original model. Vehicle entry and hand contacts still use procedural motion. The default body is now the CC0 measured figure built by `art/figure.py`. The earlier Mixamo character remains behind `?body=legacy`, is subject to separate terms and should be removed once comparisons are finished. Do not distribute the raw character in the source archive. Faces, eyes, hair, shoes and modelled garments still need better free sources. See [the people note](lab/people.md).

## How to repeat this pass

1. Start with a real in-game camera and a specific shortfall. Compare the new prop against the existing geometry at arm’s length and from the road.
2. Check [Poly Haven’s asset license](https://polyhaven.com/license) separately from the [live API terms](https://github.com/Poly-Haven/Public-API/blob/master/ToS.md). For any source check derivative use, redistribution inside a downloadable browser game, source sharing, trademarks and attribution. A free download alone settles none of these questions.
3. Keep the originals in a cache outside the game. The [register](art/malibu-one.json) pins 18 files by HTTPS URL and SHA-256. It records authors, source units in millimetres and output map widths. Run `python3 art/pack-coast.py` from the game root with Python 3, NumPy and ImageMagick 6. An optional first argument chooses the cache. No rebuild is necessary to play.
4. The packer expects these specific glTF exports. It quantizes mesh coordinates, normals and UVs for the existing Three.js loader and converts the diffuse, OpenGL normal and packed occlusion/roughness/metalness maps to WebP. Keep the original glTF exports for other engines. Replace a model by validating dimensions, pivot, facing, contact and collision first. The app uses metres and Y up.
5. Run `node art/pier-view.mjs /tmp/coastline-pier` to capture the walking and seated views in headless Chromium. Use the same camera, viewport and clock on both revisions. Run `LOGIC_ONLY=1 npm test` to check walking, seating on both sides and the full route. Label software-rendered images separately from hardware performance measurements.


## Waterfront building kit v1

Original procedural meshes, trim, signs, planter boxes and window assemblies in src/venues.js use the existing Wanderlust materials and room detail library. No additional purchased or downloaded art. Shared dimensions and palettes are in src/builder. See [World Builder](WORLD_BUILDER.md) for the scale, orientation, fixed views and rebuild procedure. Street geometry attribution is in DATA.md.

The three fixed WebGL views at the high detail setting measured 225 draws and 298,744 triangles at Cross Creek, 192 and 377,048 at Santa Monica, and 170 and 286,268 at the wharf. Counts include the rest of each scene. The new extracted Cross Creek data is about 100 KiB uncompressed.

## Golden Hour · neighborhood pass

The street and outdoor furniture use original procedural geometry in metre units. The ground follows the road's local Z axis and the restaurant doors face −X. Store names and lettering are drawn in the browser. No new third-party content was downloaded. This pass shares the previously documented CC0 stone, cedar, concrete, hydrant, portrait and sky assets, existing vegetation atlas, road palms, avatar rig and CMU walk cycles. See DATA.md for the source and terms of the terrain and playable character. The source archive still omits the character mesh. Run the documented local preparation step before building the game from source.

The street compiler supplies shared placement, heights and interaction anchors. See WORLD_BUILDER.md for what is automatic, what is inferred and what still needs authoring.

| Fixed view | Earlier draws | Current draws | Earlier triangles | Current triangles |
| --- | ---: | ---: | ---: | ---: |
| creekStreet | 225 | 289 | 298,744 | 803,868 |
| smStreet | 192 | 294 | 368,744 | 808,597 |
| sfStreet | 170 | 220 | 286,268 | 669,992 |

These are single-frame renderer counters from headless Chromium under software WebGL, 1152 × 648, high detail. Shadows, animated characters and secondary passes are included. They indicate scene cost, not frame rate on laptop hardware. The portable build grew from 35,824,619 to 35,842,326 bytes. The graphics fallback shortens the active skinned-character range and prunes balcony flowers. Limiting character detail by projected size should be tested before adding more people.

To compare revisions, use the same art/light-view.mjs capture harness in both checkouts. Run the following for each revision, substituting the appropriate capture directory. Use distinct output directories outside the production build.

```sh
node art/light-view.mjs captures/after creekStreet creekGold creekNight creekCross creekCafe smStreet sfStreet
node art/light-view.mjs captures/after sunset dreamStart
python3 art/pier-review.py captures/before captures/after golden.html art/neighborhoods.json
```

The road and pier comparison views were captured before the last neighborhood-only changes. The slider holds the camera and nominal light settings constant. Passing vehicles, NPC phase and shadow updates can differ.

## Terrace kit

All dimensions are metres. These recipes rebuild at runtime from the source and existing licensed inputs. No new art downloads are needed.

| Source | Placement and reuse | Rendering cost |
|---|---|---|
| `coffeeBar.js` | Counter in the waterfront shop frame, staff facing −X. Pump fixture also used in roadside branches. Original metalwork, tile, bags, screen and chalkboard, existing stone and walnut scans. | Six instances of the existing CC0 croissant scan in one draw, 1,990 triangles per pastry. Twelve bag labels share one draw. Distant shops skip the detailed fit-out. |
| `uniform.js`, `outfit.js`, `identity.js` | Head and chest in actor bind space, forward +Z. Original stitched bib atlas, cap and folded fabric. Existing cotton normal map, MakeHuman portraits and Mixamo rig. The fourth skin blends the matching unmarked eye region at render time. | One shared bind mesh per jacket cut, one 1,024² cloth atlas per accent and staff name. The cap, hair and bib are procedural. |
| `gardenBeds.js`, `patio.js` | Street XZ frame. One folded canopy and two woven chair backs per patio. Existing stone, wood, chaparral and agave, original coral flower spikes and bud vase. | Three rosettes per bed share one instanced draw per district. Each umbrella and tabletop adds one draw. |
| `crowdDetail.js` | Shared index reductions for the skinned body, garment and face through Three.js meshoptimizer, MIT. See DATA.md. | At 6.5 and 18 m the target index counts are 25.4% and 7.4% of full resolution, subject to error limits. Uses the original geometry if WebAssembly is unavailable. |

The terrace props and pastries are scenery. Orderable items come from the goods catalog. Matched views and actual draw counts are recorded in the Realism Lab.

## Boardwalk collection

All additions are original procedural geometry, type and shaders using the existing game assets and licenses. No new downloadable model, font, photograph or hosted service is required. Shop names and placements are invented. The generated interiors use the existing Poly Haven material library. See DATA.md for the underlying geography and rig terms.

| Source | Scale and reuse | Cost control |
|---|---|---|
| `retail.js` | Local metres, storefront faces +X. A stone arcade, cedar joinery, poles, eyewear frames, textile stacks, hanging racks and mirrors share one kit. | District surface batches, seven 1024 × 192 sign canvases, shared contact shadow. Furniture draws within 31 m or 17 m on economy. |
| `identity.js`, `outfit.js` | Driver rig bind space with +Z forward. Four fabric treatments reuse the shell and uniform cuts. | Two shared cuts, one visible at once. Four width controls affect bind positions before skinning. |
| `courier.js`, `crosswalk.js` | Insulated carrier at Spine2, reused walk rig and two signal posts derived from the street section. | Carrier hidden outside an active walking delivery. The walker uses the existing crowd detail selector. |

See [Boardwalk captures](lab/boardwalk.md) for measured frame and build costs.

## Junction and café service

The opening, 12 m apron, paired signposts and ladder crossing use the existing procedural batch, pavement and sign lettering. Local −Z faces inland. The pack defines the road names and position. The product colors, prices and menus are original game content. Existing cups, water and boxed meal props reuse the service tray pose in metres. No paid content or additional external asset is required. See [source notes](DATA.md), [placement rules](WORLD_BUILDER.md) and [costs](lab/junction.md).

## Roadbook

The local terrain grid, building rings, mapped points and their conversion are documented in [DATA.md](DATA.md) and [WORLD_BUILDER.md](WORLD_BUILDER.md). New recipe geometry for decks, railings, seating, trays, cups and food uses metres, Y up and the existing batch materials. District table props use venue coordinates. The portable walker supplies the server and lookout guides. No additional paid, hosted or third-party art is required. [Fixed views and costs](lab/roadbook.md).

## Wanderlust road and neighborhood pack

- src/assets/highland.webp and src/data/highland.json are produced by geodata/ridge.py. Attribution, license, axes and scale are recorded in DATA.md. The baked atlas costs one terrain sampler. Content is shared by all loaded cells.
- src/roomsLocal.js uses original procedural carpentry, furnishings, painted prints and signs, existing textile materials, vegetation atlas and espresso bar. Metres, +Y up, +X indoors before local rotation. The full room detail and point light are distance culled. See lab/wanderlust.md for draw counts.

## Living neighborhood

All added furnishings, window trim, structures, parked-car placements and lounge props use original procedural geometry in metres with Y up. The neighborhood reuses grass_path_3, the chaparral atlas, the existing room panoramas, plaster, textile and flooring maps, and fleet vehicles. Residents reuse the existing walker rig, poses and crowd detail levels. No new third-party models, textures or recordings. The birds and leaves use Web Audio synthesis. See [measurement log](lab/living.md) for memory and rendering considerations.

### Courtyard, lodging and table recipes

Original project geometry and canvas art in src/courtyard.js, src/gardenFlat.js, src/roomsLocal.js and src/tableService.js. Units are metres, y up, entry at local x = 0, interior toward positive x. Court rows and bays come from the district manifest. These recipes reuse the existing foliage, car, character and batching pipelines. The room TV samples the existing CC0 Illovo Beach Balcony image as screen art. No new downloaded binary art, external tiles or conversion step is required. Plate props use the regional presentation field and the existing order lifetime. See lab/court.md for view costs and DATA.md for references and limitations.

### Ocean Avenue study

Original project geometry under the repository license. No new downloaded art. The bluff kit in src/bluffScenery.js uses existing asphalt, concrete, turf, grove and palm recipes. Metres, +Y up, -Z downhill, ocean on -X. Its approach rails, worn lane markers, curb meters, lights and fencing use shared batches. The companion dog in src/companions.js uses local metres alongside the walking skeleton, distance-driven gait and a separate tail. It shares the resident visibility radius. Place data and the distinction between inferred and measured information are in DATA.md. See lab/incline.md for the fixed-view cost comparison.

### Malibu character and activities

* `art/sculpt.py` bakes CC0 MPFB deltas into the 4,515-vertex split-UV face used by the portrait library. `sculpt.js` keeps a single deformable head for the active player and fits two brow ribbons to it when the face changes. Hair in `locks.js` uses a common +Z forward head frame, two lengths and a deterministic seed. The short style adds 21,760 triangles, the long style adds 36,720. Both draw one extra mesh over the scalp. The creator backdrop reuses the existing Wasteland Clouds sky with an original painted coastline.
* `shoreGear.js` uses +Y up and +Z forward in actor metres. The longboard is 2.32 m long. Bicycle wheels have a 0.346 m rolling radius. World cameras, terrain checks and water displacement use the existing systems. The procedural bike, board, rod, compass, wildlife and their animations are original. Mobile equipment is transient. Catch and photo counts travel with the character.
* `marineLife.js` uses local positions off the road and rejects shallow samples from the tidal texture. Each pod shares a small lofted body mesh and a water ring. The animals are illustrative. Placement does not predict real sightings.

The wetland lookout uses `wetland.js` in the same metre frame as the existing timber deck. Water stays 6.4 cm below the deck, above the sand. Its shoreline is a perturbed ellipse with batched rushes, wading birds and animated reflections. The reserve removes conflicting streamed buildings and their matching collision records. This is original scenic geometry with inferred dimensions.

## Traveller fitting and chooser

`src/data/frames.json` holds two sets of transverse body sections in metres, Y up, +Z facing, from the CC0 targets in [DATA](DATA.md). Regenerate with art/frames.py. The body, seams, skinning and shading share a single fit at wardrobe changes. All six patterns use the same frame evaluator. The procedure retains the existing animation rig, with no additional draw call for fitting. Staff uniforms keep their own bind pose. Four selectable proportions interpolate between the measured stations. Hands, collars, folds and hair details are art directed.

Run `node lab/styleAtlas.mjs` with the game dependencies and Chromium to regenerate the approximately 59 KiB chooser sheet at src/assets/styleAtlas.webp. Each tile uses the in-game mesh, front camera and standard color for comparison. Only the live preview reflects custom dyes and sculpt adjustments. See [fitting checks](lab/fitting.md) for the budget and fixed views. No paid assets or remote character API.

## Directional hair and coastal photography

The five full hairstyles in src/locks.js reuse a continuous cap from src/groom.js. Both use metres in head-local space with +Z forward. The surface, brow sweep, temple and back locks are procedural original geometry using a deterministic seed. One draw per visible groom, cached per cut. The older hair cards remain on staff. The profile sheet now has one face row and separate clothing and hair rows for the two defaults. Rebuild with node lab/styleAtlas.mjs after changing either look.

The 49 game-distributed photographs cost about 4.7 MiB on disk. Browser builds request one selected view at a time. The single-file version embeds them. Regenerate with python3 art/travelPhotos.py /path/to/cache using curl and ImageMagick. A changed upstream source needs a fresh license and checksum review. Credit, file link, license, checksum and origin are in src/builder/pacificPhotos.json and [DATA.md](DATA.md#coast-guide). Remote-only images are marked with a url and excluded from that process.

### California Morning

* **Motion** · src/data/gestures.json, 4,481 bytes. See DATA.md for CMU terms, source links and conversion. Each chair sample stores a normalized pelvis fraction followed by forward fold, roll and neck pitch in radians. The stand clip is indexed backwards so 1 always corresponds to seat contact. Drink vectors hold head pitch, yaw and roll. src/performanceClips.js interpolates in phase space. No runtime skeleton or additional network fetch is needed. Vehicle transfer only borrows the fold. The authored hands, sill and foot constraints still define that motion.
* **Table** · src/tableService.js batches each serving in metres, Y up, cup pivot at the base. src/tableProps.js binds an active action to the actual serving by identity for the life of the gesture. Only the inventory serial persists. Forecourt service accessories use the same local coordinates as the tables. The visitor's own paper cup is one batch per visible seated guest.
* **Room** · src/roomLight.js projects a soft pattern from a local sash onto fixed receivers using their local matrices. The sash vector stores its center in room metres and half-width. The slat pattern responds to time and cloud cover. It is an artistic interior light approximation. Jersey normals reuse the existing textile set. The light adds no shadow pass.
* **Audio** · The grinder, steam and ceramic strikes run on Web Audio. Optional narration uses browser speech synthesis with an installed US English voice preferred. The browser may choose a network voice. Only curated public guide text is passed to speech synthesis. See lab/morning.md for rendering measurements and limits.

## Pacific Dream

The Palisades height field in `src/assets/palisades.bin` occupies 379,735 bytes compressed. See DATA.md for tile sources, reproduction and the photograph credit. No additional paid or downloadable character meshes. The pier uses the existing walkers, portrait library, knit and denim shaders and distance-based mesh reduction. The three offshore riders use the regular board, balance pose and swell. The millwork, tackle packets, umbrella arms, ceramics, tabletop and shop signs are original metre-scale batches. The shop faces the central aisle, with local +Z towards the ocean along the pier. The piling wash uses the existing Web Audio noise source. See lab/pacificDream.md for render costs.

## California Dream

The chapter adds five credited reference photos from Wikimedia Commons. The game displays attribution and links to licenses in the Coast guide. Source URLs, derivative input SHA-256s and rights information are in src/builder/pacificPhotos.json. As with the other photos, art/travelPhotos.py reduces the size and converts to WebP. The five new files total 451,840 bytes. Each image remains under its own license. No imagery from a commercial globe service is redistributed.

* Point Dume Climbing by OMCV, public domain.
* ZumaBeachCountyPark by Dave Parker, CC BY 3.0.
* El matador beach malibu by Graham, CC BY 2.0.
* Point Mugu September 2013 013 by King of Hearts, CC BY-SA 3.0.
* Ventura Pier with fishermen 2013 by Tuxyso / Wikimedia Commons, CC BY-SA 3.0.

src/parkArt.js reuses the coastal rock, sage, grass and pebble scans registered above, normalized to widths and heights in metres. The arch and outcrop use the existing aerial rocks texture. The procedural inn, overlooks and trail markers use shared geometry, signs and materials. The endpoint frame points local +Z toward the sea and +Y up. Only the tile containing the endpoint builds the landmark. All five grids share a single 863,918-byte deflate stream. See DATA.md and lab/parks.md for the geographic inputs and performance measurements.

## Highway survey and open-spandrel bridges

See DATA.md for source notices and lab/miles.md for tests. geodata/alignment.py, miles.py and edges.py rebuild src/data/coastal.json, the zlib layers coastal.bin (signed 16-bit horizontal deltas in metres), distance.bin (four angular bands per pixel, 385 units per radian), cover.bin (land class byte), coastal.webp (sRGB atlas with shared borders), lab/mileposts.csv and the extension of public/geo. Project coordinates are metres east and south with +Y up. 32 m grid, 640 m cells. The new compressed layers and index use about 3.6 MiB before web packaging. The sparse distant apron uses one additional draw and is optional at low detail. The two original viaducts use the road material batch and share a parametric model with dimensions in src/builder/passage.json. No remote service is required to play.

### Refreshed Model Y exterior assembly

See [Vehicle Lab](lab/vehicles/README.md) and [reference links](lab/vehicles/reference.html). The project-generated exterior, door liners, closure pivots, flexible sweep meshes, port and lead use original procedural geometry in metres and the existing finishes. No external vehicle code or mesh was copied. The development-only editable assembly can be regenerated with the lab exporter and Blender. The official dimension references supply measurements, not rights to manufacturer images or branding.

### Roadway references

The 16 m orthophoto replaces the broad 32 m colour grid. The gameplay texture src/assets/coastal.webp is 1,592,998 bytes (SHA-256 9fe06ab8fee4ccede08d3ae240095b8af49390b036f6efa08bd3318750ab5d3d), around 28.4 MiB decoded RGBA without mipmaps. Lab-only lab/miles/aerial.webp is 1,146,158 bytes (3d5db32e3062eee2eb811860e91f8aec1609b07c228834298cc9b1b4df835677). src/data/roadbook.json is 14,360 bytes (a4f2aa76b963ef206e81656039ad5a36be1a35b4bf9eff09273e66c14e264548). See DATA.md for USGS and OpenStreetMap sources and WORLD_BUILDER.md for regeneration. Board graphics are original canvas art in waymarkers.js. Each active board uses one 512×128 texture, disposed at sector eviction, and a backing and posts in the shared geometry batch. Vegetation uses the existing chaparral atlas. Architectural end bays use the same local metre axes and batch as each building.

## California motor courts

The [motor-court kit](lab/motorCourts.md) is original generated geometry with a metric road frame, including its double sliding doors, reception and bedding. It reuses the project's registered walker, uniform, textiles and room artwork. The site names, layouts and colors are invented.

## Municipal pier kit

Original metre-scale editable source in `src/pierScenery.js` and `src/builder/oceanPark.js`. Three.js Y up, XZ in district coordinates. Shop fronts face negative Z, with awning, fascia, menu and interior relative to a single front edge. No additional mesh downloads. Reuses the existing scanned pier-deck channels (repeat over 1.22 × 1.82 m), instanced pier-seat, promenade rigs and licensed journey pictures. The two ride structure passes share a local frame. Twenty tub and canopy pairs take two instanced draws. Low quality shortens the visibility radius and walker range. No external conversion step. For full-scene costs open the smDeck, smCustard, smPark and smWheel capture records in lab/benchmarks/current. See DATA.md for source attribution and approximation boundaries.

## Pier 39

The San Francisco outing adds original batched geometry, generated sound cues and data. It reuses the pier deck material and bench, character rigs, shop service, existing CC BY-SA pier photo and the inlet wildlife mesh with a new neck, ears, colouring and pose. The body and head each use a single instanced draw for the colony. Lower detail reduces the animal count, update rate and range. No additional texture downloads, package dependencies, external API keys or marketplace files are required. Generic amusement kits would still need new moving mounts, an aligned camera and the pier-specific bays and bridges. See [the source notes](DATA.md#san-francisco-pier-39) for credits and limitations.

## Golden Journey

The three additions to the existing travel photo collection total 254,468 bytes. Rebuild just these entries using `python3 art/travelPhotos.py /path/to/cache dragon italy lombard`. Verify [the credits and source notes](DATA.md#golden-journey) before changing photographs. The new cooking signs, ornaments and planting use the existing Three.js batches, painted canvases, vegetation atlas and terrain materials. No new engine, paid asset, remote service, asset kit, shader sampler or downloaded model is required. See [the lab](lab/golden.md) for units, costs and limitations.

### Pacific highway planting and exposed cuts

The southern coast uses the existing chaparral atlas (grass and sage), palm
grove, terrain scans, weather and surf textures. The low-cost foliage recipe
uses the same wind and light response as existing ground cover. The poured
barrier is an original profile built in metres on the road cross-section.
No new art download or new runtime dependency. The regional photographs
in the comparison viewer retain their source licenses in the viewer. See
[the drive study](lab/sun.md) for limitations and cost.

## Santa Barbara Channel study

The optional comparison gallery uses [Gaviota State Park](https://commons.wikimedia.org/wiki/File:Gaviota_sp1.jpg) by Antandrus, public domain, converted to WebP from the 500 px Wikimedia Commons thumbnail. Five project photographs are reused with their original credits and licences in lab/benchmarks/photos.json. These reference images show regional context from different viewpoints. The new road signs, track, trestle, campers and gardens use original geometry and the existing palette. See DATA.md for railway attribution.

## Central Coast road study

Three additional reference photographs appear in the comparison gallery. WebP conversions retain the listed licences. Images are separate from game textures.

- [Gaviota-tunnel.jpg](https://commons.wikimedia.org/wiki/File:Gaviota-tunnel.jpg) by DillyLynn, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), resized to 1100 pixels wide.
- [Slofield.jpg](https://commons.wikimedia.org/wiki/File:Slofield.jpg) by marya / emdot, [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/).
- [Monarchs Overwintering in Pismo Beach](https://commons.wikimedia.org/wiki/File:Monarchs_Overwintering_in_Pismo_Beach_%2838429466036%29.jpg), Pacific Southwest Region USFWS, public domain, limited to 1024 pixels wide.

The tunnel reuses the sandstone material from parkArt and the same scanned rock texture. Country verges share the chaparral atlas, arbor shapes and the existing road geometry batch. No additional external models, packages or runtime texture requests.

## Microsoft Rocketbox avatars

Ten adult avatars (Female_Adult_01, 02, 03, 05, 08, 12; Male_Adult_01, 05, 07, 08) and eight animation clips from https://github.com/microsoft/Microsoft-Rocketbox at commit 0943055db6ec570bcef9f2c8b41c9e5467c808f9, MIT License, Copyright (c) 2020 Microsoft; the licence text is kept at `src/assets/rocketbox/LICENSE.md`. Converted by `art/rocketbox.py` with FBX2glTF; textures resized to 1024 px (head normal 512 px) WebP. Metres, source rig and names unchanged. Used by passers-by, the player and `?lab=rocketbox`. Modified: the player variants `pf` (Female_Adult_03, skin colour lightened to match Female_Adult_08, trousers repainted as denim) and `pm` (Male_Adult_07, blazer, shirt and trousers repainted, hair darkened) use colour maps repainted by `art/rocketbox.py`; the `pf_*` and `pm_*` files are those maps. The `*_apron.webp` masks are generated by the same script from the avatars' mesh positions.

Nine adult avatars (Female_Adult_01, 02, 03, 05, 08, 12; Male_Adult_01, 05, 08) and eight animation clips from https://github.com/microsoft/Microsoft-Rocketbox at commit 0943055db6ec570bcef9f2c8b41c9e5467c808f9, MIT License, Copyright (c) 2020 Microsoft; the licence text is kept at `src/assets/rocketbox/LICENSE.md`. Converted by `art/rocketbox.py` with FBX2glTF; textures resized to 1024 px (head normal 512 px) WebP. Metres, source rig and names unchanged. Used by passers-by, the player and `?lab=rocketbox`. Modified: the player variant `p08` joins the Female_Adult_08 body with the Female_Adult_03 head and hair, and `p08_head_color.webp` is that head's colour map with its skin colour matched to the body avatar by `art/rocketbox.py`.

Native game: `godot/people/maps/*.webp` (45 files, 8,663,730 bytes) are derived from the original TGAs of Female_Adult_01, 02, 03, 12 and Male_Adult_01, 05, 07 at the same commit and under the same MIT licence. Atum World's `tools/person_maps.py` makes them from `godot/people/maps.json`; source hashes are in `godot/people/SOURCES.sha256`. They hold gloss and skin/hair shares, strand directions, larger normal and colour maps, and hair colour spread under transparent texels. The `pf` and `pm` repaints are kept, with a missed patch of the player's skin repaired. Cost is in [the people notes](docs/godot-people-look.md).

Native boarding: `godot/people/motion/*.bin` (seven clips, 176,456 bytes) are body and root motion from `Assets/Animations` at the same commit and under the same MIT licence: `f_try_door_outwards`, `f_sit_down_table_right`, `m_sit_down_table_right`, `f_sit_stand_up_table_left`, `m_sit_stand_up_table_left`, `f_turn_right_90` and `m_turn_right_90`. `godot/people/motion.mjs` converts them with FBX2glTF at 30 samples a second and drops fingers and face. Paths, source hashes and lengths are in `godot/people/motion/sources.json`. Metres, source rig. Only the build reads them. The footage and papers in [the boarding notes](docs/godot-boarding.md#how-people-really-do-it) were references only and are not in the repository.

## Scanned building finishes

One definition per finish in `src/builder/finishes.json`; the shared building shell (`buildings` in `src/environment.js`, patched by `src/finishes.js`) maps every wall and pitched roof in metres from its own plane. A façade family in `src/builder/facades.json` names a `surface` for walls, a `roof` for pitched roofs and an optional `masonry` share with its own wall colours. A second place gets these from its family data alone.

| Surface | Scan and author | Real size | Maps shipped | Bytes |
| --- | --- | --- | --- | --- |
| `plaster` (default) | [White Stucco](https://polyhaven.com/a/white_stucco) by Amal Kumar | 2.0 m | existing 1K colour; new 768 px relief | 118,512 (existing) + 43,814 |
| `brick` | [Factory Brick](https://polyhaven.com/a/factory_brick) by Rob Tuytel | 1.5 m | 1K colour, 768 px relief | 237,196 + 92,032 |
| `clay` | [Clay Roof Tiles 02](https://polyhaven.com/a/clay_roof_tiles_02) by Amal Kumar | 2.5 m | 1K colour, 768 px relief | 136,502 + 91,756 |
| `plain` | none: weatherboard and sheet-metal families keep their procedural grooves | | | 0 |

- **Licence.** Poly Haven, CC0 1.0. The API that served the files has no licence field and polyhaven.com asset pages were blocked in the workspace that added them, so the per-asset statement was not re-read there; it rests on Poly Haven's library-wide CC0 policy already recorded above. Re-check the three pages from an open network.
- **Rebuild.** `python3 art/finishes.py [cache]` verifies the six pinned downloads in `art/finishes-inputs.json` by size and SHA-256, converts them with Pillow and rewrites `src/data/finishScans.json` (measured size, bytes and mean albedo). `--pin` re-records the inputs. Originals stay in the cache.
- **Scale, orientation, placement.** Metres, Y up. U runs level along the face, V up the wall or up the roof slope, so courses stay level on rotated parcels and tile runs follow the fall. The scan's mean albedo is divided out, so the regional palette sets the colour and the scan supplies mortar, tile and tone variation.
- **Cost.** 601,300 bytes of new maps (five files), inlined like the other textures. No added draw calls or triangles. One relief read per shell fragment, plus one colour read on brick and clay. Five more textures on the GPU (about 21 MB with mipmaps, estimated, not measured). Light graphics and the adaptive economy state turn the scans off through `scanDetail()`; `?scans=off` forces that for comparisons.
- **Not covered.** Flat roofs, kerbs, pavements other than the existing scanned sidewalk, landmark and study blocks that use `src/surfaces.js`, and walls drawn as plain quads on a brick building (trim, returns, porches keep the family colour as painted render).

## Baked trees

One definition per species in `src/builder/trees.json`, drawn by `src/treeCards.js` and placed through the existing `grove.at` call with a species id instead of a plate number. A region places one with data: `streetTrees.species` and `speciesShare` in a district pack (Santa Monica uses `jacaranda` at 0.7).

| Species | Source and authors | Source size | Shipped | Bytes |
| --- | --- | --- | --- | --- |
| `jacaranda` | [Jacaranda Tree](https://polyhaven.com/a/jacaranda_tree) by Rico Cilliers, guidance Rob Tuytel | 3,863,832 triangles, 208 MB buffer, 19.4 m tall | 3,155-triangle card model (2,555 wood, 300 cards), 4-triangle stand-in, 2048 px colour atlas, 1024 px normal atlas, 1024 × 512 stand-in image | 807,329 |

- **Licence.** Poly Haven, CC0 1.0. polyhaven.com was blocked in the workspace that baked it and the API record carries no licence field, so the per-asset statement was not read; it rests on Poly Haven's library-wide CC0 policy. Re-check the page from an open network.
- **Rebuild.** `node art/trees/bake.mjs jacaranda` (npm dependencies, Chromium for Playwright, Python 3 with Pillow). Seven inputs are pinned in `art/trees/inputs.json` by URL, size and SHA-256 and fetched to a scratch directory that is removed afterwards; the source is never committed. Output hashes are recorded in `src/data/trees.json`; a second run from a fresh download reproduced them exactly. New dev dependency: `meshoptimizer` 1.3.0 (MIT), used only by the baker.
- **Scale, orientation, placement.** Metres, Y up, trunk foot at the origin, as modelled. The game scales the 19.4 m model to a planted height of 8–11 m (invented, not surveyed) and derives the collision stem and crown reach from the baked record.
- **Modified.** Wood simplified; leaf clusters re-rendered onto cards and reused across the crown, so the crown follows the source's cluster positions but not its exact leaves; boughs take an invented bark mapping; a darkening toward the crown's middle is baked in; no blossom.
- **Cost.** Inlined like the other textures: `index-*.js` +1,085,081 bytes. About 28 MB of GPU texture with mipmaps (estimated). Per block of trees, one stand-in draw and one card-model draw in each pass; 30–67 more draw calls and 5–9% more triangles in five Santa Monica views (software-measured, see [the region note](lab/region.md)). A place first built on Light graphics plants the old plates instead.
- **Not covered.** Palms (no CC0 source found), other species, planters that hardcode plate numbers, leaf sharpness under about 8 m.
