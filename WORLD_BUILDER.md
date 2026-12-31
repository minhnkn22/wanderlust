# Wanderlust World Builder · v1.1

## Correct a single view on a long drive

Choose a camera station and heading, then compare the road to a geolocated reference. First check whether the ground image loads and stays fixed when the map moves. A missing summit needs elevation data. A lane count needs a road survey. Keep the vertical datum for the road and ground consistent, and interpolate bridge decks between dry approaches when the elevation survey sees the stream below.

For local relief, feed extra readings to the [Atum World terrain compiler](places/bixby/atum/tools/landscape/README.md#optional-ground-beside-a-road). Choose samples by geography and keep them near the closest section. The triangle that receives a tyre or a foot is the one that is drawn. Keep the original data and checksums, test a section boundary as well as the new view, then drive through it both ways. See the [California recipe](places/bixby/sources/through/README.md#local-relief-and-through-lanes).

For a suspension bridge, survey the road at the far end as well as the towers. Project both carriageways into the tower frame. Measure any offset on a straight before fitting the turn. Keep the cable span straight, then use the shared compiler’s `approach_offsets` to turn the deck, railings, trusses and lamps together. Check the ends and the support feet against the terrain the player sees. [Marin](places/bixby/sources/stretches/sf_gate/README.md#marin-approach--31-december-2026) includes the source readings, inferred parts and a check of the exported model.

For a lighting seam that follows the camera, drive through a short series of neighbouring stations at the same sun angle. Compare moving and stationary frames. Check the ground receiving the shadow and the height and distance of the ridge casting it. A deeper shadow map fixed one view at Point Mugu but moved the line to another. [The wider test](records/runs/california-evening/README.md#the-shadow-before-the-rock) kept the lane clear at all 17 stations. Check each display density and inspect the moving frame times separately.

## Connecting a streamed road to a story

A town, a full terrain survey and a narrow road profile can share one trip. The [California drive](places/bixby/sources/through/README.md) connects all three. Set out each road in its own metre frame, tie it to the source coordinates and keep its historical station separate from the distance measured on the new deck. The pier shows how to register a finer survey without applying the statewide correction twice.

1. Build an Atum World profile and its local lane links. Use an overlap at each end. Keep each section's own coordinates and the offsets of its neighbours. Sample tighter bends more closely.
2. Describe the scene in the journey data. A crossing in [the connections file](places/bixby/game/data/through/connections.json) has two approaches. Author a point, heading, target, speed allowance where needed and an optional departure from a different street. Keep triggers clear of doors and parked vehicles.
3. Map each stop to a section and a station. Check the actual forward and return lanes. A drive-through mark can be visited without a shop interior. Give an interactive stop its own tested approach, use and exit. Preserve the checkpoint ID when replacing a placeholder.
4. Register optional ground photos in section-local X and Z. Mask the pavement and image boundaries. Keep core lanes and terrain independent of the image request. Give the section ownership of its decorations, solids, lighting and cleanup. Remove a landmark's old footprint during conversion, before generating houses or vegetation.
5. Verify a missed download, a return from a save, a reverse trip and a smaller installation. Record the elapsed time in the car separately from loading and simulated rest stops. [The fixed views](records/runs/california-through/README.md) show the tested release. [The source and checks](places/bixby/sources/through/README.md) include the command sequence.

## Connecting a coastal drive

Follow the [West Cliff survey](lab/cliffSurvey.md) to build the road, approach and land surface in one local frame. Use metres east and south of an existing street node. Trace the shoreline east to west with the ocean to the south. Rotate another coast into that frame before baking. Keep the approach endpoint and road junction at the same position and elevation. Register the gateway, block IDs, turn indices, stop distances and seats in the [route pack](src/builder/cliffStops.json). Recheck indices after changing the survey.

Use the [route sampler](src/cliffRoute.js) for directions and lane positions, and the [land triangles](src/cliffGrade.js) for planting and foot contact. Keep [buildings](lab/cliffHouses.md), [groves](lab/cliffTrees.md), [shore](lab/cliffCoast.md), [offshore activity](lab/cliffLife.md) and [landmark details](lab/cliffLight.md) in their own layers. Reuse the existing highway entrance and return planner. Run `node lab/cliffDrive.mjs` and `node lab/cliffTrip.mjs` to check both directions and the playable trip. Verify stop access, the grade at the street connection and shoreline gaps from the road and on foot. Publish the derived data with the [source notices](DATA.md).

## Connecting local streets

Bake [connected blocks](lab/blockNetwork.md) from the street survey. Use joint locations shared with the main route. Keep separate layers for the source survey, estimated widths and grades, accepted building rings, and decorative placement. Use [blockGraph](src/blockGraph.js) for lane positions, junction levels, wheel and foot contact, directions and street selection. Choose a [planting profile](lab/blockLandscape.md) and facade family per region. Mark every measured and inferred feature in the source notes. For each new town include a junction and an off-highway start in the comparison gallery. Recheck street links after a rebake because the internal node IDs are versioned by survey. Run `npm run lab:neighborhoods` before shipping. Check driving through the seam both ways and a walk beside a shop.

## A town along the route

Use the [street-level workflow](lab/townBlocks.md). Extract junctions and footprints into separate survey packs. Keep stable building and intersection IDs. Reuse the road frame for entrances, maps, contacts, sidewalk paths, lamp timing and steering. Use frontage overrides for individual photographed corners. Verify the through road, crossings and a G return from both a wide and a narrow branch. Run `npm run lab:blocks` and `node lab/streetTrip.mjs` with Node 24.

## Expanding a road corridor

Use the [regional terrain workflow](lab/ranges.md) before individual landmark work. Bind skyline, local contact, farm parcels, roadside styles and vegetation intervals to the same road frame. Extend the regional data in the linked recipes. Check an open-water ray, a cross-slope view and a street approach with the same camera before and after. Record the difference between a GPS-tagged camera and a reference for the general area. Keep road elevation, number of lanes, individual tenants and vegetation as separate claims.

## Repeating the coastal studies

Begin with the [camera and survey workflow](lab/benchmarks/README.md). Keep a photograph's camera uncertainty, date and licence with the file. An inferred storefront style or shaded relief is evidence about appearance only. Align the road, datum, ridgeline and walkable ground first. Inspect the result from both a travel lane and a pedestrian view. Include the existing site as a regression fixture when adding the second one.

For curbside cycle lanes add an optional `bikeway` to a district definition. Supply width in metres, signed side relative to each run's ordered direction, and a list of uninterrupted block endpoints [x0, z0, x1, z1]. Use X,Z coordinates within two metres of a single at-grade mapped centreline. Leave drives, accessible approaches and crossing gaps out of the runs. The builder snaps to the tangent and half-width from the road pack, independent of source way direction. The Santa Monica example is five separate runs, about 312 m. Exercise reversed input ways, both verges, grade-separated roads and a moved fixture with `node lab/benchmarks/check.mjs`.

## Repeating a graded street frontage

A district with `relief` can carry `streetRuns`: the terraced frontage kit of a hotel lot, placed along a street without a venue. See San Francisco's Bush Street and [the build-out note](lab/cityBuildout.md). Each run has a stable `id`, `front` [x, z] on the building line at the run's centre, `facing` (1 looks toward −X like a lot, −1 toward +X), `axis` and `curb` as positive distances from the building line to the road axis and kerb, `span` as half the run's length, and `fronts`, `trees` and `bays` as offsets along Z from the centre. Fronts are `apartments` or `gallery` only. Leave `grade` out: the compiler fits it between the relief levels at the two ends, and an end that meets an earlier run or lot on the same axis takes that level. Give facing runs the same centre and span so both sides share one street surface; the compiler rejects a seam above 2 cm, a front on a lot, on another run or across a mapped road at least 4 m wide.

Generate runs from the map extract with `node tools/streetRuns.mjs <district> <recipe> --write` and a recipe such as `geodata/streetRuns.sf.json`. The street must run along district Z. Frontage widths and storeys come from mapped footprints; front type, colour, trees and parked cars are seeded inventions. Run `node lab/streetRuns.mjs`, then add probes and views to `lab/cityBuildout.json` and run `node lab/cityBuildout.mjs`. Each run costs about 20,000–30,000 triangles of building and 14,500 a parked car.

## Adding controlled intersections and moving traffic

Add an optional `avenues` section to a district in `src/builder/districts`. See Santa Monica for an example. Coordinates are the district's projected X,Z metres, with Y up. Set `inlandFrom` to the X boundary above which network traffic replaces the older boulevard stream. Place that boundary away from the junctions. The transition is local to the player. Traffic outside the active area is not persistent.

* Give `routes` endpoint pairs as [x, z, x2, z2] more than 80 m apart. Run `npm run lab:lanes` after changes to the graph, junction, or endpoints. This calculates both directions independently with the same one-way constraints as the town navigator. A final stretch of connected edges lets moving cars clear the destination. The baked file uses integer centimetres for X and Z, metres for road widths and continuation distance. Check paths in both directions for narrow streets, turns and dead ends.
* Each `intersections` record needs a stable ID, two road names and widths in corresponding order, center, bearing and offset. Bearing is yaw in radians for travel on the first road, zero faces −Z. Offset advances the signal clock in seconds. This recipe assumes a near-right-angle four-way crossing, right-hand traffic and widths of 6 to 24 m. Do not place it at a grade separation. The renderer uses the same frame as the stop and walk logic. The walk phase crosses the first road on the positive local Z side.
* The district and lane packs are registered by filename. `npm run lab:check` rejects stale lane files and tests the simulation. Share a drive in the opening district via `?avenue=<id>`. For a new place record the source, verify real-world geometry, label inferred details, test turning, walking and through access, and capture new comparison frames.

## Building a connected trip

Use `src/builder/pacific.json` for the origin venue UID, local departure hour, optional finish and ordered entries in the roadbook. Each entry resolves to one of the named destinations in navigation. Keep display names unique and update both files when renaming a destination. The finish landmark carries `finish: true`. Use independent local coordinates for streets and metres along the main route for travel. The hotel, field notes, café, rental and inventory systems share their normal state throughout.

Terminal district packs have a gateway. Center is the origin of the highway frame in the town. Outbound must match the accessible end of the local routing graph in data.entry. Direction is +1 for increasing chainage, −1 for decreasing. Both supplied terminals align local −Z with increasing chainage. A mid-route spur instead uses the junction recipe. Check the overlapping pavement and drive both ways before publishing. Geographic extents in the pack and in extracted data must agree. Test real reachability for a landmark in both directions. A mapped pin alone proves nothing about street access.

Rebuild the western LA and SF waterfronts with `cd geodata && python extract.py sm sf` using requirements.txt. The spatial index retains physical walls when meshes are discarded. The 170 m cells load façades inside 585 m and release beyond 710 m. A regional suspension span has end points, height, deck width, clearance, tower separation, colour, look target and preview pose. Its embankment bounds restrict fence placement to a run of shoreline. Test approaches with `SPINE=1 npm run lab:north`. Use `npm run lab:coast` for older locations. Check `lab/north.md` for remaining limitations.

The first reusable unit is a storefront block on a local street. One versioned JSON catalog supplies a café, surf shop and hotel. The three California districts share that catalog, gameplay code and renderer. Each supplies its own layout, local identity and map projection. See [standing instructions](AGENTS.md) and [the engine decision](ARCHITECTURE.md).

## Try the same interaction in different places

| Start on foot | Café | Other interiors | Architectural treatment |
|---|---|---|---|
| [Cross Creek](/?district=creek) | Solstice Café | Canyon House, Point Surf | Terracotta, pergolas, recessed hotel, smaller dining room |
| [Santa Monica](/?district=sm) | Dune Café | Breakwater Surf, Mariner Hotel | Continuous balcony fronts and a taller hotel |
| [Fisherman’s Wharf](/?district=sf) | Fog Bell Coffee | Portside Hotel, Tideline Surf | Projecting bay windows and contrasting trim |

Walk forward with W and press E at the counter. Try buying coffee, getting a wrap, sleeping until sunset and returning to your car. T opens travel. Search for Cross Creek for fast travel, or choose a business for directions to its door. G enables assisted driving with or without a destination on local streets. Only the Cross Creek pack provides a continuous highway junction.

For a specific lot, use a URL such as `/?district=creek&stop=ranch`. Existing single-parameter shop links remain supported. A normal launch still starts on the highway.

## Where changes belong

| Concern | Owner |
|---|---|
| Shared room type, menu, dimensions, table rows and board rack | `src/builder/catalog.json` |
| Available colours and street profiles | `src/builder/regions/*.json` |
| District identity, local coordinates, landmarks, lots, staff, projection, traffic profile | `src/builder/districts/*.json` |
| Derived map layers | `geodata/extract.py` → `src/data/<district>.json` |
| Graded street frontage away from a venue | `streetRuns` in the district pack, generated by `tools/streetRuns.mjs` from `geodata/streetRuns.<district>.json` |
| Pure validation, lot placement, occupancy, seat and interaction queries | `src/builder/compile.js` |
| Automatic content discovery and coast station resolution | `src/builder/index.js` |
| District visuals, interiors and obstacles | `src/district.js`, `src/venues.js`, `src/storefront.js`, `src/rooms.js` |
| People, purchases, navigation, prompts and saved visits | `src/people.js`, `src/market.js`, `src/navigation.js`, `src/play.js` |

The compiler imports no renderer. Each lot uses a stable district/lot ID for visits and a separate deterministic seed for detail. Display names and order may change. Keep existing IDs in saves. Legacy names are read through the original lot's legacyVisit field. Other renderers can consume the layout and implement their own meshes.

## Add a district using the existing kit

1. Write a district file matching the fields in `src/builder/districts/creek.json`. Use a unique lowercase ID matching the filename. Select an existing region, palette and style. Keep one district at station 0 and one at “end”. Intermediate stations are metres along the route. Pick a clear vehicle spawn.
2. Define geo.tile as a Web Mercator zoom 14 tile. geo.tiles lists neighbouring tile offsets, including [0,0]. geo.origin is a point in the base tile's 4096-unit, Y-down frame. Rotation in degrees aligns the principal street to the Z axis. The extractor converts to local metres with X right and Z down. Use a lon/lat entry or a local tile marker named entry for the highway exit. Check the data license and export attribution in DATA.md.
3. From geodata, run `python3 extract.py <id>` with Shapely 2, mapbox-vector-tile and curl. Omit the ID to rebuild all districts. The importer uses cached PBF files first, then the snapshot URL in get.py. Historical snapshots can expire. Keep a permitted cache for reproducibility. The distributed build already includes the extracted JSON.
4. Place each lot by its front door [x, z]. The current shell faces negative X, extends 12 m toward positive X and spans 16 m in Z. Upper levels exclude the ground floor. Table positions are X coordinates in the kit frame where the threshold is at 14 m. Optional centerline points are ordered [z, x] pairs. Lanes are signed X offsets for decreasing and increasing Z respectively.
5. Run `npm run lab:builder` with Chromium available. This exercises the compiler and real gameplay through Playwright. Review the arrival, parked car, approaches, crossings and neighbouring buildings in game. Inspect the imported layers for missing streets and water. Record corrections in the pack. Keep fictional overrides distinct from survey evidence.
6. Run `npm test` and `npm run build`. Use `node art/light-view.mjs dist/blocks creekStreet smStreet sfStreet` to reproduce the current comparisons. Package those shots into a portable gallery with `node art/district-review.mjs dist/blocks dist/districts.html`. Render counters include the whole shot. They are not laptop frame-rate benchmarks.

## Streets, light and people

A district can supply a **street** with start, end and crossing in local Z metres. The main street must run roughly along Z with its centre within five metres of the origin. The supported shop side faces negative X. Select a continuous mapped road at least seven metres wide. The compiler in `src/builder/street.js` samples transverse sections, corrects widths for slope, splits the shop-side walk at mapped driveways and lowers the crossing. It derives clear walking intervals and places furniture in the kerb zone. The footprint and height queries feed the renderer, obstacles, seated poses and walk cycle.

A café gains a terrace where the sidewalk is wide and level. The table and seats belong to the plan, so `src/patio.js` and gameplay share the same coordinates. `src/boulevard.js` lays slabs, attaches streetlights and foliage, and passes the closest shop to two local lights. District pedestrians use the shared walker rig. Their distance along each walk drives the feet. They turn at driveways and look toward a nearby player. Low graphics mode shortens the distance at which animated characters are drawn.

Use **gardenSites** for additional [x, z, height] palms, in metres. Inspect those hand-placed roots against the map after a data refresh. The optional **horizon** preset `coast-dem` is specific to the extent of the current elevation rasters. It produces three distant bands from bearings around the district origin. The skyline does not change with local topography beneath the player. Other regions require their own elevation source.

A scenic **approach** defines a starting highway station, decimal hour, trip title and destination lot ID. This registers the drive in the pause menu and at `/?drive=<district>`. The same cruise system handles the approach. With a junction, append `&near=1` for the last 145 metres.

For a through-highway turn, supply **junction** with local centre `x`, `z` and highway label `route`. Compute the district **station** by projecting the mapped centre of the intersection onto the current highway line. Verify the entry marker is within 14 m. The supported template places the district on the right side of the forward highway. Local −Z points inland and local +X runs opposite highway progress. The approach expects a roughly perpendicular road, 12 m wide where the last 15 m meet PCH. Check the pavement seam, linework, sightlines, both lane paths and barrier clearances with the three lab views. A skewed intersection, a ramp or a route endpoint needs a different connector. Omit the junction until its geometry is verified. The original endpoint transition remains available.

`src/junction.js` transforms poses. `src/approaches.js` opens the roadside. `src/streets.js` supplies the shared graph to directions and town driving. `src/townDrive.js` chooses a reachable curb approach, rounds corners and integrates progress. Use `node lab/town.mjs` and `node lab/districts.mjs` to check the simulation and the full journey.
 Use `&light=evening` or `&light=night` with a district walking link.

## What the tests protect

- `node lab/builder.mjs` compiles every installed pack, reverses lot order, exercises a synthetic fourth layout with a relocated café and rejects invalid IDs, bad assets, blocked spawns, overlap and road conflicts. Road clearance uses the shell rectangle and inferred widths for roads at least 4 m wide. Footpaths and projecting awnings still need visual checks.
- `node lab/districts.mjs` starts at Cross Creek and checks all registered businesses. It positions a walker on each sidewalk, walks through the opening, checks the room, clerk and action, walks back out, saves, reloads and tests Cross Creek fast travel. For a patio it also tests sitting down and getting back up, then exercises the scenic highway handoff. California regression tests also cover seating and the existing pier trip.
- A neighboring building's height controls the exposed portion of a side wall. Custom lots supersede conflicting source footprints in the scene. The raw map download remains intact.

## Limits and next proof

Roads and surrounding building footprints come from map data. Business names, lot placement, interiors, storefront architecture, traffic paths and most finishes are authored approximations. The current builder supports one ground-floor shell, flat districts and a primary street. Upper floors are exterior detail. Currency and driving side are metadata for the current US implementation. A new traffic system, language or country needs additional work. The district packs currently ship together and visited scenes are cached.

The next proof should be a corner block with an angled frontage and a working intersection. The current crossing has markings and a lowered kerb on the shop side. An alternating walker crosses at the local signal. Other pedestrians follow authored paths. Use the same local transform for meshes, collisions, entrances, walking paths and audio. Test an opposite-facing storefront on a second street. Before scaling to cities, stream and evict districts, preserve stable saves, and validate intersection routing and pedestrian paths. Special landmarks such as the Malibu pier still have separate implementations.

## Service and street furniture

Each waterfront lot emits two seeded planter footprints. Keep dimensions and placement in the compiler. The street draws the stone, agave, flower spikes and trailing vines from those records. The venue uses the same centres and half extents for collision. Test a shifted café, a different district and reversed lot order with `node lab/builder.mjs`.

The regional **cafeMenu** supplies stable id, name, price in cents, item category, preparation seconds, color and caffeine flag. The supported categories coffee, water and meal correspond to the room catalog props and the bag. The café UI uses `src/cafe.js` for the subtotal, rounded gratuity and one-time charge. The market holds a per-category queue for purchased servings. Older undifferentiated items are consumed first. Pricing and labels still use California's English and US dollars. Add local prices and formatting before shipping a new currency. The lot provides the café name, staff name and accent. The espresso fixture in `coffeeBar.js` takes a counter origin in metres and can be placed in roadside or district shops.

For an order, pass the compiled venue UID to the market alongside the display name. The market owns time, cash, bag and receipt. The tray reads progress to lift a product, solve the arm and wrist pose, and release it. It cannot grant an item. Closing the interaction leaves the original saved visit keys intact. The player side still uses inventory transfer. The shared hand controller does not simulate contact forces between fingers and objects.

The district skips detailed room contents beyond 34 m from the counter, or 20 m in economy mode, with 3 m of hysteresis. The room shell, entrance, counter position and seating remain in the plan. Pedestrian index reduction never changes path following, conversation range or the player mesh. Test staff faces, the seated player's knees, the crossing and distant room transitions after changing proportions.

## Retail and crossing recipes

The optional district `mall` field defines one row facing +X. `front` is the threshold of the middle shop in local metres. The shell extends 7 m toward −X. Leave at least 3.6 m clear on +X for the arcade and choose `pergola` or `gallery`. Use three unique bay numbers −1, 0, 1 at 9 m intervals. Each shop takes a district-unique ID, kind, name, staff and paint color. Keep the street, café and retail entrances connected. The pack author is responsible for surveying the promenade, water, gardens, sidewalk and parked car access. The compiler rejects overlapping shops, mapped road intrusions, blocked spawns and invalid rates.

Supply the region's `trade` section in integer minor units. The available categories in `src/livelihood.js` define which look changes each shop can charge for. Café and shop dispatch use compiled businesses and bay order. Stable district/business keys connect deliveries, map destinations, clerks, visits and snapshots. The plan keeps the waterfront venues and retail units in separate collections for their distinct shell builders. Use `businesses` for shared interactions. The regional price list is independent of the 3D fixtures. Adding a new kind of inventory still needs catalog and interface work.

A street crossing uses the compiled curb endpoints, stripe center and stop lines. The simulation steps with district traffic in seconds. Signal lenses, poles, torso tracking and the crossing walker live in the renderer. Run `npm run lab:check` for the moved and reordered retail fixture and two simulated traffic timesteps. Run `node lab/districts.mjs` for the walk-in and transaction checks in all three districts.

## Roadside stops and seated service

Keep the route in metres from Santa Monica. Add a unique ID, a named point and zoom 14 tile, a caption, a short local observation, a guide, a photographic prompt and source to src/builder/coastStops.json in driving order. From geodata run `python waypoints.py` with the pinned requirements installed. It locates the named feature, projects it onto the Census route and stores the GPS position and cross-track error separately. Verify this offset against the intended turn, particularly at bends and parallel roads. Coordinates in the notebook belong to the mapped point. The rendered bay lies on the road. Check the path in both directions and verify the pedestrian approach. A scan flag requests Terrain Tiles and OSM building outlines. A bluff object specifies the local rearward offset and ocean-side end of a raised viewing walk. Validate its clearance against the selected outlines and local relief before publishing.

The bay faces along increasing station. Positive local x is inland and positive z is behind the northbound vehicle. src/stops.js shares the anchors and walkway between collision, height, seating and interaction. src/lookouts.js batches local geometry and animates the guide. The notebook records visits, conversations, time spent resting and photo counts in the trip save. The actual photo files use browser downloads. For another region, supply regional side conventions, language and units before reusing this California pack.

District streets are clipped linework. Keep the width and XY list in slots 0 and 1 and append direction, grade and permitted vehicle class. A null class excludes motor vehicles. Intersections on different levels connect only at matching line ends. src/townDrive.js works backwards from the local highway exit and limits destination candidates to roads with a way back. Disconnected players may be repositioned. Walking has a separate graph. Test with `node lab/town.mjs` and `npm run lab:coast`.

A café seat carries its venue ID and table centre and height. Preserve aisle and door clearance when moving furniture. src/dining.js derives the service path and timings, src/tableService.js renders the server and dishes, and the existing ticket and portion records own the wallet and food. The server uses a simple aisle path. More complex floor plans will need obstacle-aware routing. Seated service uses the district café menu. Benches support items the player already carries.

## Hotel lots away from the main block

Use a normal hotel lot with a surveyed `front`, optional `gps` in longitude and latitude, `address` and `parking` in local [x, z, yaw radians]. Include the street in the district extract first. Parking marks a satellite lot outside the central sidewalk run. It uses the same hotel actions, collisions, counter, signs, service menu, navigation UID and rest rules. Check the curb, vehicle clearance, foot access and route back to the main network. Set `architecture` to `twin-bay` for three-facet projecting windows with a central fire escape. Set `breakfast` to true for morning meal service. See `sf/golden-gate` and `STAY=1 npm run lab:north`.

Gateway approaches sample the driving centreline in district space. Building footprints and roadside planting respect that reservation. Keep district paint below the highway deck. Run `STREETS=1 REVIEW=/tmp npm run lab:north` when fitting a new endpoint, and verify both directions.

## Reusable road and room recipes

Keep district coordinates in metres. Assign a lot a front point and an integer quarter turn in the room frame. Use placed, dimensions and roomPoint from src/builder/roomFrame.js for the camera, collision, services and tests. A guest-room recipe uses the hotel rest actions without a clerk. A surf-kitchen uses the shared café ordering, table service and consumption system. Menu variants belong in region.menus. Choose the origin, breakfast venue, order IDs, tip percentage and final pin in the itinerary pack. Independently parked lots are outside the pedestrian delivery arcade.

The highland corridor factory takes a versioned configuration, packed terrain, service locator and vista locator. Keep the same alignment for projection, collision, visual cuts, lane widths, traffic and pilot. Chainage is horizontal distance. The loaded world translates vertically by minus the current road height, with vehicles posed relative to that datum. See lab/corridors.mjs for a moved fixture. Source paths and atlas packing are currently wired to the California build. A separate country still needs its own licensed data, road and signage rules, local calibration and review.

## Daily life and mapped blocks

Use local metres. A gateway district with a streetTrees recipe uses the inlandFrom threshold for the additional streetscape. The road widths come from the district extract. The renderer-independent blocks and paintIntervals in src/builder/block.js identify at-grade crossings, divide street paint into continuous runs, and project a building frontage onto its nearest road. Source footprints stay authoritative for collision. src/neighborhood.js combines street detail into 150 m cells and keeps furniture collision data resident. Frontages use the existing glazing, the garden kit uses the chaparral atlas, and roadside parking uses the shared fleet and mesh simplifier. The geometry, colors and stop markings are inferred.

Optional café hours use two integer minutes after midnight, with an exclusive closing time. A club of regulars lives in the district locals array. Each record has an id, name, tip and ordered schedule. Each schedule entry includes from, until and line. Use at with a café ID and seat with a zero-based chair index for a visit. Keep seats 0 and 1 free for player arrivals. Set laptop to true to add the workstation. Use path with two curb coordinates and optional run for an outdoor routine. The clock determines location even if a district was unloaded. The compiler rejects overlapping appointments and competing seat reservations.

Room lighting in src/roomLight.js projects the modular glass opening onto the floor using the shared sunlight direction, room rotation and cloud cover. Changing the mullion spacing or window heights in src/roomsLocal.js also requires changing that projection. Furniture uses local coordinates. Keep through routes and seat approaches clear. The guest room and café use the same surface and ambient shading methods.

See [the living neighborhood review](lab/living.md) for limits and test commands.

### Daytime menus and courtyard service

Give a lot a regional menuId. Each dish has a stable id, price in cents, inventory class, preparation time and color. Optional section, detail, presentation and options control the board, table props and ticket. Each option group lists [label, extra cents] pairs, starting with a zero-cost default. Configure from the source row each time. Save item IDs and selected labels for repeat orders so the menu can reprice them. The venue receipt records completion at payment. Only an onward pin for that venue advances. Quantity left in a bag never gates the drive.

A surf-kitchen with parking can declare a court in metres. Depth and rows extend out from the door along negative local x. Bays are signed local z offsets. The compiler checks separation, player clearance and street overlap. It appends two bench anchors per picnic table after the existing interior seats. Each patio seat carries its table point, surface height and camera direction through the same service and regulars systems. If an existing lot moves, record previousFront for older saves. Keep the central aisle clear. Run node lab/daytime.mjs and the browser checks in lab/court.md before shipping a placement.

## Coastal inclines and trip controls

Use the district's projected local metres. For a northbound descent in the negative Z direction with the ocean to the left, supply a bluff record like the one in the Santa Monica district. Set name to a matching labelled road. Place crest and bottom within three metres of its endpoints, with monotonically advancing Z through the cut. Set the rise and approachRun in metres. Check the grade limit during compilation. Use grade.height for surfaces, actor contacts, vehicle pitch and scenery. Survey other orientations in an appropriate local frame. Retain a flat fallback when there is no bluff. Verify road paint, pedestrian space, clipping at both ends and the gateway in both directions. Re-extract and rebuild lanes after changing the district bounds.

The optional parking strip is defined by a centre segment, a half-width, a name and a rate in cents per game hour. Test both edges and the driving lane. A path shift with dog enabled adds a companion. Attach the route planner to the directed driving graph and use the actual steering line for Autopilot. Keep geographic coordinates out of the keyboard, camera and map renderers. Check a short route and a cross-district route with the clock running.

### Guest parking

Use the existing courtyard and front-door frame. The guest vehicle is centered 2.83 m outside the court depth, perpendicular to the frontage and facing the entrance. Set `court.guestBay` to the signed lateral offset from the door. Allow 4 to 9 metres of run along the frontage before the space and more than 3.15 metres to the next stall. The sign of this offset must agree with the approach direction. Keep the space outside road polygons. The opening example uses −5.3 metres. The guest-space drawing, return point, clearance and steering all use parking.js. The old parking triple remains the fallback for sites without a guest bay.

Run `node lab/opening.mjs` for rotated fixtures, then drive the site with normal traffic. Confirm the curved approach clears all obstacles, the driver can reach a table, the exit path clears the parked cars, and the drive rejoins the lane. The current recipe assumes a single perpendicular customer stall and a near-parallel street approach. Angled or multi-level garages need their own path and clearance validation.

### Optional regional outings

Author stations, accessible shore intervals, marine habitat and venue references in a regional chapter like `src/builder/malibu.json`. A stop has one route anchor, district ID or venue UID. Bind venue entries to the same compiled doors the planner and autopilot use. Descriptive precinct names can sit above invented shop names. The second district in `lab/outings.mjs` demonstrates a reordered route and venue pair. Validate table assignments after moving café lots. Schedules use local minutes and can reserve seats or follow a short walk.

For a new coast, supply a compatible signed shoreline grid, ground sampling and water level before opening swimming. Inspect land access, vehicle parking, both ends of the swim zone, local wave height and the return walk. Deck fishing needs a mapped deck frame and clear casting spans. The current deck is a landmark. New regional data alone cannot create unsurveyed landmarks or replace visual review.

### Narrow courtyards

Author optional court.width, buildingDepth, buildingHeight and offset in metres. The offset shifts the long shell along its frontage relative to the entrance. Use court.depth for the outdoor strip, rows for table distances out from the door and stations for increasing lateral positions relative to the door. Each point gets one picnic table and two seat anchors. Leave 3.85 m between stations and more than 3.7 m either side of the doorway. The compiler checks margins against the shifted shell. Keep the guest bay and six surrounding spaces clear of the aisle and collision probes. If changing a live site, preserve its venue ID and previous frame for old saves. Verify approach, dismount, service in both directions, packed order and return to the road. See the Santa Monica district for a measured example and DATA.md for the parking adaptation.

### Travel guide

Each location pack supplies ordered stories, photo records and the same destinations as navigation. Bind a story to one area ID, venue ID, travel target name, route region name or explicit route station in metres. Prefer a stable venue ID to a display name. A target must exist in the local graph. Attach an original summary, source, place label and ordered photo IDs. Optionally add a named feature, detail, further reading and a radius. Rebuild, then check opposite directions and overlaps. For another country replace the content at the integration boundary. The distance, trigger and state logic in src/guidebook.js is independent of Three.js.

Specific sites take precedence over regions. The current place has an exit margin to suppress jitter. A visit unlocks its checkmark independently of buying anything. Profile deletion clears that player's discoveries. Browsing alone never earns a visit. Keep rights and source links on every view and preserve the ability to read when an online-only image fails.

### Morning routines

Define a local once in the district with a stable ID. Use the same ID for conversation history, clothing variation and the phase of their gestures. Specify a schedule in local minutes. A seated segment points to a venue and seat, with an optional laptop. A walking segment supplies a path. The compiler validates opening hours and duplicate seat reservations. Reserve player access and leave both sides of the entrance clear.

For a forecourt, benchWalk uses the first row, the chair and table centers, and the door transform. It routes a visitor down the inside aisle from the counter side of the entrance. Other rows and interiors retain a seated transition. Avoid authoring an approach through another table. Test both edges with rotated venues using node lab/californiaMorning.mjs. Schedules are recomputed from world time. Greets persist per profile. Movement between separate scheduled locations is implied.

Each new guide story inherits voice playback. Keep the title, story, feature and detail intelligible when read aloud. Narration is opt-in per player and stops on minimize. Recording narration and adding pronunciation overrides remain possible independently of the content model.

After changes to road topology, run npm run lab:lanes and npm run lab:morning. Ambient routes follow directed continuations for roughly two minutes at town traffic speeds where the road graph permits. Spawn positions exclude the extended segment. The simulated morning should arrive at the guest bay, leave the space in reverse and merge on its own.

## Waterfront stops

In a chapter pack set the drive start in road metres, hour on the local clock and a stable stop ID. An optional negative pullout gives the ocean-side offset in metres from the highway centerline. Only use it where there is a clear, tested gap, including space for the door. Test crossings in both directions before adding a second one. An approach route is a sequence of short, collision-tested goals expressed in the landmark's local frame. Keep segments under 50 m and finish in range of a free seat. The existing pathfinder replans each segment.

For rotated seating use a table anchor and an aisle expressed in the same frame. Project every waypoint into the simulation frame once. Give the table surface and floor heights in metres. The same ticket, inventory and tray renderer handle town and pier orders. Supply the menu, staff, shop stock, portraits, conversation and riding paths in the chapter data. Upgrade effects are multipliers on the bite window, delay or board speed. Use stable gear IDs across locations sharing a product. The hardware of a new landmark, local transform and clearance still require review. Run `npm run lab:pacific` and retain before and after views.

## Connected park excursions

Author a route stop with a stable ID, a trailhead in the road frame, a guide, a topic, a source and a supported trail type in the chapter. Use a matching geographic record in geodata/reserves.py. Keep the access point, mapped feature and final playable waypoint distinct. The chapter owns names, activities, wildlife and lodging. The generator owns placement. The park registry joins on ID and validates the stop against the generated station. The renderer, phone, return guide and collision tests read that registry.

Run the generator from geodata using Python with numpy, scipy, Pillow, Shapely and mapbox-vector-tile. It uses get.py's cache and the existing road survey. Verify station, GPS and offset against the resulting src/data/reserves.json before publishing chapter changes. Do not put the tile cache in the distribution. The little-endian int16 grid stores road-relative height in decimetres, distance inland in quarter metres and distance to trail in decimetres. Negative shore distance represents water. Per-grid offsets count int16 entries. Keep authored walks inside the fully weighted tile interior. The final point defines the landmark origin. The normalized sea direction is in the global X,Z plane.

Run node lab/parks.mjs and npm run lab:parks after changing the route. Inspect the path in both directions, in particular any sharp survey kink. Compare camera views at the same clock time. Add credits for new images and run the guide validation. Paths may be interpreted for accessibility. Describe that explicitly in DATA.md.

## Long routes

Keep every sample in the route’s common metre frame. Use geodata/alignment.py for the geographic tie. The z14 extraction and z12 elevation pass share the same nearest-station transform. To rebuild from the project’s road line and the existing high-detail packs, install numpy, Pillow, scipy, shapely and mapbox-vector-tile. From geodata run `python miles.py` then `python edges.py`. Keep the input caches locally. A missing raster or vector tile should fail generation rather than silently invent a district. The existing 60 closer Malibu sectors and the independent Big Sur footprints remain authoritative within their spans.

For a new route, supply the road points and geographic tie, change the protected spans and sector boundaries in the conversion scripts, then author src/builder/passage.json. Each ordered section has a start in metres, a display name, a roadside style and a licensed photo ID. Local survey boundaries and grade constraints are explicit. Fit the arch centre and span to the mapped bridge interval and sample the ground below it before placing piers. Compare a side view and the tyre path in both directions. No bridge may narrow the playable lanes. Details such as piers and roofs are fitted models, not measured as-built plans.

Run `npm run lab:miles` and the tests in lab/miles.md. Use the CSV to choose positions independently of the default showcase. Save the old and new views with identical camera settings before changing the review. The overall workflow is portable. The local imagery, protection boundaries, street classes, licence review and artistic validation still require work for each new region.

### Calibrating the route

After the base survey and edge pass, run `python colour.py` and `python roadbook.py` in geodata. The first reads USGS aerial tiles from the survey cache and stores colourSamples independently of the coarser elevation grid. The second produces version 1 roadbook data. Each span begins at a station in metres and carries road class, route reference and name. Each marker has a station, a kind (water or place) and a label. The route start must be zero and stations must strictly increase in each array. Empty names or classes on spans record unavailable matches. Keep the optional local bridge spans in the same metre frame. The sign lead uses both ends of a deck where available.

Supply a new alignment and a compatible cache for another route. Confirm local road naming and sign conventions. Review any unmatched sections before changing lanes, parking or navigation. The present renderer uses road class for surface and verge treatment only. It preserves the existing drivable lane geometry.

Run `node lab/miles.mjs`, the production build, then `node lab/mileReview.mjs`. Visit coast.html to check the forward heading, aerial alignment and external street references for each mile. Save review notes locally and export the JSON log. The browser review uses a separate origin per hosted preview, so export before changing hosts. Replace both the sheet layout and associated labels for routes beyond this edition's 452 miles.

## Opening a surveyed storefront

Use the [coffeehouse placement and test guide](lab/coffeehouses.md). Keep the existing parcel, cut one opening in its close façade, and share the same local metre frame for floor, camera, people, furniture, map, audio and service. Place a second example on a different street bearing. Check the full path back to the driver’s door, including the sidewalk step. Review [existing systems and asset choices](lab/reuseReview.md) before adding a new library or custom kit.

## Waterfront connections

[The Pismo recipe](lab/waterfronts.md) links a named approach, a street
node and a georeferenced deck. Its floor, obstacles, service points, lamps,
seating, routes, residents and chart share a plan. Keep the street and pier
bearings independent. Test both the wet edge and contact on the approach
before adding a second site. The [survey notes](lab/pismoResearch.md)
distinguish measurements from artistic choices.

At roadside lodging, resolve the motel floor and driveway before any
generic curb height. Keep the wall, doorway, counter and furniture tests.
A clear route alone does not guarantee the character can cross a change
of height. Exercise actual movement from the parking lot through reception
and the outside bedroom entrance with `npm run lab:motelEntry`.

### Connecting a street, waterfront and shore

See [the two-town recipe](lab/waterfrontDay.md) for arrivals, shops, stamped purchases, layered terrain, programmed local walks, meeting points, fairground routes and return tests. Record public geometry and invented scenery separately in the regional pack. Use the same frame for service prompts, path targets, collisions and artwork. Check both sides of every junction between surface types, including a saved position below a deck. A straight clear aisle alone cannot prove that a character can enter from the adjacent street.

## Sampling a second coastline

See [Monterey](lab/monterey.md). Use local metres, `seaSide` relative to forward travel, a coast closure for peninsulas, and stations increasing along the road. Check the tie grade before connecting the parking and highway recovery logic. Give stops stable IDs and use the same trail coordinates for foot navigation, terrain, vegetation avoidance and the chart. Verify the whole exit, parking, out-and-back walk, on-foot save and return to traffic in the actual simulation. Check both directions from every stop and sweep sidewalk transitions at 2 cm spacing. Capture the old and new build with the same lens and time. The Lab generates coverage.html and coverage.json from matching views each build. A region still needs a real photo review, both driving directions, foot access, save continuity and a physical laptop check before visual signoff.
