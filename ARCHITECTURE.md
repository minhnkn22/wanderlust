# Wanderlust engine decision

## Native foundation · 21 December 2026

[Atum World](docs/atum-world.md) is the shared Godot engine. Develop reusable systems upstream and pin tested revisions in each game. Malibu is the proving ground. Target AAA photorealism against reality in motion. Preserve Three.js as historical work and an independent playable edition. Its appearance and implementation are not acceptance criteria.

## Shared foundation · 21 December 2026

Apply the [golden slice brief](docs/golden-slice.md) to new work. For the first social interaction pass, the simulation supplies conversational intent and the avatar's live eye position. The face controller handles the current skeleton conventions independently of place. The scenery exporter omits portrait descendants. Reuse in another period or setting should require a different cast, activity data and art. Another skeleton still requires an adapter.

## Foundation decision · 20 December 2026

Godot is the primary target for new development. The earlier browser-first decision below records the origin of the current shared data and recipes. Preserve that working edition and independent profiles. Keep time, weather, locations, actors and simulation separate from rendering. Bind surface finishes by material role and physical scale. Reuse those roles across locations and periods, with local assets and placement supplied by content. The current native bake still relies on browser recipes and the original survey. A general world authoring pipeline remains to be built.

**Accepted on 15 December 2026 · Browser first · Malibu One**

Use **Three.js with WebGL 2** and a custom JavaScript simulation. Continue shipping a static web build and a self-contained offline edition. Fund no cloud GPU service and buy no assets during this phase. Revisit the decision when we have comparable measurements of the same playable Malibu scene.

## Manual driving and vehicle physics

The garage shares one set of vehicle parameters in `src/vehicles.js`. The manual steering step in `src/handling.js` runs on both streets and Highway 1. Both presets use a bicycle model. The controller maps keyboard input onto a normalized steering rack, then computes the wheel angle from speed and the selected car. The same mapping drives wheel animation and the transition between manual control and Autopilot. Existing motor, energy, road grade, navigation, traffic and collision systems stay in charge of their respective states.

The [handling comparison](lab/handling.md) uses the same Rapier running gear in two configurations. The game runs a constrained chassis at 120 Hz with one contact platform per tire. The lab also lets it drive freely against test surfaces. Road location, steering, Autopilot, grade, coarse terrain contact and obstacle clearance remain game state. Only the player's car runs the additional simulation. It produces relative pitch, roll and lift for both the cabin and exterior from acceleration, local road texture and impacts. No world coordinates enter Rapier, avoiding loss of precision far from Santa Monica. A lightweight response covers Light mode, loading and WASM failures. Keep traffic and the classic sandbox independent.

The module is installed locally and emitted as a versioned asset by Vite. The portable packer embeds that module, including the WASM and license. Check both activation and fallback when changing the dependency. A complete rigid-body replacement would need continuous collision shapes and surface normals across streamed tile seams, plus an assisted controller capable of following the same route.

## Walking from a pier into a city

An optional district outing connects a compact deck visibility graph to an ordered, reversible corridor. Local navigation checks obstacles, while parking, orders, seating, the simulation clock and the player stay in the district. A destination can prefer roads in a corridor by reducing their route cost. Bounds and weights are part of the route cache key. This keeps one-way restrictions, normal routing and player takeover intact. The [western waterfront study](lab/bayside.md) covers placement, tests and remaining hand work.

## Reusable world content

Read [AGENTS.md](AGENTS.md) and [World Builder](WORLD_BUILDER.md). Three California districts use a shared store catalog and a renderer-independent placement compiler. Add a supported variant through a district pack. Extend shared logic only for a new capability, then exercise it in another layout. Keep the current route and bespoke landmarks playable as they migrate.

The street compiler exposes curb sections, pedestrian paths, patios and ground heights as plain data. Local WebGL modules own paving, vegetation, luminaires, plates, lettering and distant relief. Keep these replaceable. When adding destinations check the placement tests and compare the fixed views as described in WORLD_BUILDER.md.

## Why it fits

The game should open from a link on an everyday laptop. The browser renders locally, so more play time does not require more server GPU time. CarOS can use HTML, CSS, browser media controls and supported embeds directly. Local input avoids a video-stream round trip. The tradeoff is a hard dependency on the player's hardware. We own the world loader, physics, animation, editor tooling and optimizations that a full engine could supply.

| Alternative | Decision and reason |
| --- | --- |
| WebGPU within Three.js | Benchmark a small rendering pass later. The current code uses WebGL render targets and custom shaders. Test image parity, frame times, memory and browser support before changing the default. Keep a WebGL 2 path. |
| Godot 4 web export | Defer. Godot offers an editor, physics and animation tools. Its [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) currently uses WebAssembly and the WebGL 2 Compatibility renderer. A port would require rebuilding game integration without gaining its desktop Forward+ renderer on the web. Reconsider if scene authoring and animation tooling become the main bottlenecks. |
| Unreal Engine desktop | A valid later option for a downloadable edition on stronger hardware. The player runs the GPU locally. No streaming service is required. Expect significant rewriting of renderer, gameplay integration and UI. |
| Unreal Engine Pixel Streaming | A later experiment for a high-end streamed edition. The browser receives video and sends controls over WebRTC. Each independent driver needs a running simulation and rendering capacity. Several sessions may fit on one machine. Measure input delay, compression, concurrent sessions per GPU, idle time and bandwidth. |

## Costs that change the decision

[Epic’s standard game terms](https://www.unrealengine.com/en-US/license) allow free development. The general royalty is 5% of qualifying lifetime product gross revenue above US$1 million, subject to the license and exclusions. Recheck before distribution. [Pixel Streaming](https://dev.epicgames.com/documentation/en-us/unreal-engine/overview-of-pixel-streaming-in-unreal-engine) can run on an existing suitable PC for a private experiment. A hosted version introduces operating costs even when the game earns nothing.

A useful estimate is billed host-hours × host rate + outgoing video data × transfer rate + other services. For a single user playing 30 hours, an illustrative $1 per billed host-hour means $30 in compute with prompt shutdown, or $720 if left on for a 30-day month. These numbers illustrate utilization, not vendor quotes. The local browser version still incurs delivery and hosting costs if published.

## Boundaries to maintain

| Layer | Current examples | Direction |
| --- | --- | --- |
| Asset preparation | art/malibu-one.json, art/pack-coast.py, geodata | Preserve source units, coordinates, formats, licenses and reproducible conversions. Keep offline masters separate from browser derivatives. |
| Place | src/data, public/geo, src/coast.js, src/pier.js | Keep site geometry and placement separate from traffic rules and interactions. Move California-specific constants to destination data as each system changes. |
| Simulation | src/powertrain.js, src/traffic.js, src/journey.js | Use metres, seconds and stable IDs. Save state independently of visible meshes. A replacement cup or car should behave like its predecessor. |
| Rendering | src/coastProps.js, src/film.js, src/interior.js | Own model loading, shadows, quality, animation and camera transforms here. Reuse meshes and materials. Test close and distant views. |
| Player and UI | src/play.js, src/console.js, src/tripUI.js | Keep inputs, local saves, browser media and CarOS attached to simulation actions. Preserve controls and offline play. |

These boundaries are a refactoring direction. The current game still shares state and scene objects across layers, especially in play.js. A future engine port can reuse source assets, data and tests more readily than JavaScript or shaders. Portability is a design goal, not a one-click export.

## Next experiment

Use one persistent cup as a small test across all layers. Order at Moonbucks, carry it to a parked car, place it in the cupholder, drive to the pier, pick it up, sit and drink, then save and reload. Verify one charge, one cup, the same remaining volume, and accurate hand and cupholder contacts. Repeat with a different cup mesh. Capture the same sunset drive and pier walk on a named integrated-GPU laptop before committing to larger assets or another renderer.

## First lab pass

[Wanderlust Realism Lab](lab/README.md) adds an editable Blender assembly, CC0 scan conversion, a controlled walk replay and a local shader experiment. The WebGL 2 probe ran in the test browser. WebGPU had no working adapter there. Keep WebGL 2 as the shipping renderer pending real-device game measurements. The site registry starts the move toward data-driven scenery and collision. The existing California road network, wet sand boundary, driving rules and services still require regional work.

## Joining roads

Keep the global road in route metres and the district in its own metric frame. A district can declare a junction in its pack. Near the turn both render roots are visible and one owns the simulation. Switching ownership transforms position and orientation for the camera, player and parked vehicle. Town and highway traffic still spawn independently. The shared street graph and assisted path integration are renderer-independent. See [World Builder](WORLD_BUILDER.md) for the supported frame and geometry. Future endpoint and ramp recipes should use the same pose transform and continuous-motion tests.

## Opening, saves and contact ownership

The regional journey pack owns the route, starting venue, breakfast order and persistent checkpoint IDs. The opening frames the actual guest room, driver and vehicle using the room and vehicle coordinate helpers. The accounting layer records a café visit when a ticket commits. The checkpoint predicate reads that record without inspecting the order contents. Stops have independent earned flags. The world does not assume that the player moved consecutively through the list.

Profiles use browser storage with three slots per player for style, manual trip and automatic progress. The original account keeps the old style and manual save keys. The automatic snapshot uses the manual trip serializer and restoration migrations. A stable snapshot is taken every 12 simulation seconds, when a milestone clears and on page exit when possible. Transient poses during parking, transfer, jumps, recovery or item actions defer snapshot replacement. The checkpoint list can still advance. Presentation, traffic and route following rebuild from the stopped state. No server, cloud sync, security boundary between players or shared browser tab locking is provided.

The guest bay is optional in the courtyard recipe. Use a lateral metre offset in court.guestBay. Omit that offset from the occupied bays. The road graph ends near the door, and the local path uses the street pose and the same stall center as the paint and checkpoint. See WORLD_BUILDER.md. Moving traffic displaced by manual contact coasts and retires beyond the local simulation radius. Parked props that move are tracked separately from the static index so reusing a pooled mesh does not undo that movement. Local displaced traffic and scenery reset after reloading.

### One body, two spaces

People share one skeleton and one body file. Garments, head seat, props and motion are authored in pattern space, the rest pose recorded in `art/pattern-rig.json`. `figure.bin` stores a measured position and stretch per joint. `walker.js` applies them through the bone rest positions and inverse bind matrices, so anything bound to the skeleton takes the measured proportions. A different body shape is a new joint table and mesh from `art/figure.py`, with no change to garments or motion. `bodyFrame.js` reads the hip table in `src/data/figure.json` so jackets clear the body they are worn on. `lab/figure.test.mjs` checks the data without a renderer.

### Character and chapter persistence

The local player ID owns a set of saves. Its display label can change without renaming the traveler. The character name, four build refinements and fifteen shape values belong to the studio snapshot. The license plate stays on the vehicle. First-run creation precedes the prologue and blocks simulation until a valid name is saved. Existing trips without names keep their inventory and position. The in-game editor uses the same renderer and retains shop pricing. Audio starts enabled and waits for a browser gesture to unlock the context.

Regional stops resolve into existing navigation destinations. The chapter guide reads the same visit map as the save system. A visit records arrival independently from activity counters. Swim state follows the measured distance across the waterline and the shared swell function. `outings.js` keeps bite windows, board speed and location resolution independent of the renderer. Ride equipment returns when changing world or handing off to Autopilot.

## Pacific Dream integration

The renderer-independent terrain sampler takes grid metadata, a typed array and geographic coordinates. Headlands owns the regional transformation. The director supplies continuous lens and boom targets to the existing tracking rig, with manual takeover. Town and waterfront dining use the same ticket and pose system. Optional service waypoints allow non-orthogonal rooms and landmarks. The shop persists equipment IDs in the player pack. The WebGL 2 renderer remains the distribution target. The local comparison harness could not obtain a working WebGPU backend. There is no evidence here of a speedup on player hardware.

### Connected coastal drives

West Cliff Drive and Monterey share one byway system. A through road can start directly at a registered highway junction or beyond an existing street network. Road and shoreline sampling, bank side, ground and walkability, turns, navigation, park access, checkpoints and the Travel menu follow one route definition. The scene kit delegates local landmarks and activities. The [Monterey study](lab/monterey.md) covers a second orientation, point-in-polygon shoreline and actual park access. Use the [coverage index](lab/benchmarks/coverage.mjs) to plan comparisons. It counts camera evidence only.

## Mapped urban piers

`src/builder/oceanPark.js` holds local coordinates, concessions, ride parameters and the pedestrian network. `pierVisit.js` compiles the counters, seats, wheel poses, fishing reach and static contact bounds. The renderer adds contact boxes from the same coordinates as its track supports, stalls and entry columns. Give each venue a durable ID independent of array order. The visibility graph checks district walkability from the current position, including the actual car door on return. The regular local walker handles dynamic obstacles. The regular cafe ticket, per-venue order memory, sitting, fishing, camera and ride controllers own the interactions. Travel shortcuts park the car at the district's existing pier arrival. The public game accepts no raw coordinate or collision overrides.

Run `node lab/cityPier.mjs` for a shifted, reordered layout and `npm run lab:pier-trip` for a Chromium trip using actual controls. The latter replaces frame presentation on an isolated Vite test server and never injects a teleport during a walk. The separate Realism Lab camera runs render and compare actual pixels.

## San Francisco and Santa Monica pier visits

The registry in `src/builder/cityPiers.js` connects a district ID, Travel entry, URL key and stops in local metres. The same district loader, signed-depth shop rectangles, opening hours, receipts, walk graph, seats, timed activity camera, visit records and return-to-car controller serve both places. A landing point selects the main deck when a map also includes marina fingers or detached floats. Match the gallery and Travel entry to the same site ID and test the whole return path after adding street furniture.

The Santa Monica wheel uses a vertical orbit and suspended cabins. The SF carousel has a horizontal orbit and alternating mounts. The lookout uses a stationary narrow lens. Geometry and animation live in `src/harbor.js` and `src/pierScenery.js`. Authoring new rides or a new architectural type still takes design and implementation work.

* `node lab/cityPier.mjs` checks both layouts and translated, reordered fixtures.
* `npm run lab:pier-trip` checks Santa Monica. `SF=1 npm run lab:pier-trip` tests SF from Travel to the two windows, carousel, K-Dock, bench and back to the car. Both fail on an emergency relocation.
* `npm run lab:capture -- sfPier sfOven sfCarousel sfDocks` refreshes four fixed 1280 × 720 views for comparison. Calls and triangles include the district. They are workload indicators, not measured laptop frame rates.

## Golden Journey

The ordered book and street layouts live in src/builder/golden.js. Coordinates are local metres in the district, with Y up. Bind frontage details to the lot UID. Freestanding sights publish the same point to the map, album and scenery. The street renderer derives foundation bounds and garden anchors from the local transform and the district street labels. Kitchen records in src/builder/kitchens.js use metres northbound on the regional road and resolve to the existing service layout. Reuse the storefront, shopping budget, visit plan and paid checkout for every new dish.

src/goldenRoute.js resolves stable page keys against current travel targets. The album, tastings and optional JPEG thumbnails belong to the existing profile pack. A saved departure can carry an onward page key and previous order count. The primary route and normal breakfast remain independent of this optional detour. Render and UI modules depend on these data contracts. The data layer has no GPU or DOM dependency.

### Regional verge profiles and drive starts

`builder/sunCoast.json` holds route intervals and profile parameters. The
pure functions in `coastBands.js` validate and select planting in road space.
`coastDetail.js` emits the chosen plants to the existing grove, consuming
the two banked and narrowed road rows. The same span check still owns the
left guard, its collision and its access gaps. The concrete alternative
is decorative. Keep the shoulder clear of stops, junctions, bays and bridges.
Background lots without a plausible grade are filtered before their contact
bounds are recorded. The coastal grid uses `reserveBed` in the shared height
function so rendering and contact use the same park transition.

`builder/malibu.json` passages are shared by the travel menu and
`?coast=<id>`. They start the existing trip controller, with a named stop
or the southern endpoint, and never require a second navigation graph.

## Parallel features on a road corridor

Use road metres and stable interval IDs in src/builder/channel.json. Place names resolve against the roadbook. channelRoad.js validates each family independently and orders the data before use. channelArt.js builds roadside batches and collision bounds from the same local frame. channelTrack.js samples both ends of each track segment against the terrain, interpolates between mapped bridge landings and emits walking contact from the rendered deck. Missing samples end a run. Keep the existing junction, forecourt and walking clearance checks when adding another corridor. Imported railway points are offsets from the registered route, so regenerate them after changing the alignment.

Run node lab/channel.mjs for spatial and data-order checks, npm run test:channel for the two simulated drives and npm run lab:channel for the saved comparisons. See lab/channel.md for coverage limits.

## Roadside sites and tunnel clearance

The local pack in src/builder/central.json stores a stable ID, the station interval in metres and the side of the road. Positive side is right when driving along increasing station. Add another planting interval or covered section through data. The independent site compiler rejects duplicates, overlaps within a family and invalid section sizes. A tunnel currently assumes one covered two-lane carriageway and a six-metre section cadence. The cantilevered rock beyond the portal is scenery. Do not schedule an entrance, ramp or service stop inside the bore.

The mesh, automatic low beams, precipitation cover, walking and vehicle clearance, forced camera limits and director transition consume the same section. The tunnel renderer reuses the existing rock scan, bridge metalwork primitives, weather system and vehicle spotlight. The farm and grove kit extends the existing batches and combines local seeded planting with the normal street clearance checks. Keep the geometry seed local to the site when adding variations.

For every highway terrain tile, CPU samples and map lookups stay in survey coordinates. A separate render buffer is centred on the tile to preserve projection precision. The material restores absolute horizontal coordinates for texture alignment. A pressure change updates the matching local vertex height. The fixed Shell Beach view at road metre 299,278 exercises a previously failing camera position near the corner of a terrain cell.

See [the Central Coast review](lab/central.md) for test commands, costs and approximations.
