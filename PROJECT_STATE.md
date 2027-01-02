# Wanderlust · Project state

## All 17 stops playable & King City Supercharger hub · 2 January 2027

All 9 formerly dormant coastal stops — **Malibu Pier**, **Santa Barbara (Stearns Wharf)**, **Pismo Beach**, **Piedras Blancas (Elephant Seal Rookery)**, **Ragged Point (Bluff Trail & Inn)**, **Gorda (General Store & Deck)**, **King City Supercharger & Salinas Valley Diner**, **Point Lobos (Cypress Grove)**, and **Santa Cruz (West Cliff & Mark Abbott Memorial Lighthouse)** — are now live and playable end-to-end, turning the entire 17-stop Santa Monica → San Francisco road trip into an attraction-to-attraction journey. Built on a single reusable data-driven `story/places/attraction.gd` runtime (shared decks, solids, walking spots, venue anchors, seats, docent NPCs, Atum charging posts, night lights, and automatic road-tree clearing) with all 3D models and visual reviews performed by Claude Opus 5.6. Passed all 65 headless tests (`checks.json`, including new `tests/attractions.gd` 48/48), Chrome WebGL2 checks (~47–60 fps, 0 console/WebGL errors, ~105 MB boot download), and Opus's two-pass visual GO ([log](DEVELOPMENT_LOG.md), [checks](records/runs/california-all-attractions/README.md)).

**Queued next:** pin Atum World Round 12 (`bc7e816d`: Santa Monica sloped lawns, opt-in browser budgets, `road.exclude_foliage`, `beam_shadows`) and add an **Outfit picker** to the traveller chooser (and mid-trip wardrobe switching) so faces aren't locked to one outfit pack.

## Seventh and eighth rounds of the engine · 2 January 2027

The current playtest is `v-a20965e82c39`, on the private link, pinned to Atum World `b35a4242` ([#157](https://github.com/anka-ventures-labs/atum-world/pull/157) and [#158](https://github.com/anka-ventures-labs/atum-world/pull/158)). Browser saves now mirror synchronously to `localStorage` with serialized IDBFS flushes (`window.atumSyncFS`), Dewey Street holds steady 60 fps (`16.7 ms` p50/p95, `16.8 ms` max), and the pre-recorded shader list is refreshed to `2,079` programs (`0` missed on ordinary start) ([log](DEVELOPMENT_LOG.md), [checks](records/runs/california-eighth-round/README.md)).

## Sixth round of the engine · 2 January 2027

The current playtest is `v-162d4fd6d029`, on the private link, pinned to Atum World `2dd1484d` ([#155](https://github.com/anka-ventures-labs/atum-world/pull/155) and [#156](https://github.com/anka-ventures-labs/atum-world/pull/156), landed at `9ee30b25`). Cruise control, parking bay selection, charger search, legacy save import, room acoustics and corridor crossings now come from Atum World, with seven regressions caught during the swap fixed upstream ([log](DEVELOPMENT_LOG.md), [checks](records/runs/california-sixth-round/README.md)).

## What the playtest left over · 2 January 2027

The current playtest is `v-9bd7832e079c`, on the private link. The camera stays under doors, R sets the car on a road that leads on, and the café's card in the guide shows the real café from above ([log](DEVELOPMENT_LOG.md), [checks](records/runs/california-last-three/README.md)).

## The road goes on · 2 January 2027

The road no longer ends where the line does: the page keeps the next 80 km ([log](DEVELOPMENT_LOG.md), [checks](records/runs/california-road-goes-on/README.md)). N is gone, the writing was gone over, the front door opens, the clock is on the map.

## Take your time · 2 January 2027

This playtest was `v-5902b766769a`. An opening film, a screen to choose the traveller, the house with its shared area and host, an autopilot for the whole trip, a cruising speed, arrows on foot, a screen in the car with films and games, and a guide to the places one passes ([log](DEVELOPMENT_LOG.md), [checks and timings](records/runs/california-take-your-time/README.md)). The streets round Dewey Street and the café are closer to the real ones. Trips saved in the version before go on where they were. There is no new offline copy of it.

The host, the traveller, five people at Bubuey's and the hotel's reception can be pictured performers in the owner's own build ([CAST.md](places/bixby/CAST.md)). The viewpoints still have the older people. Before such a build goes to anybody else, it has to be settled which tool made their pictures and whether its terms allow it.

Next: the second round of Atum World ([STATE.md](places/bixby/STATE.md)), then the date palm, the tiled house and the plain walls that the first streets still lack.

## The worn road · 1 January 2027

The [playtest before](records/runs/california-worn-road/README.md) was `v-1a1729f4c787`, and is still there as a separate offline installation. Highway 1 has wheel tracks, oil, cracks, repairs and worn paint. The towns use sixteen building styles with their own tones, roofs and gardens. Land in the distance is coarser and drawn once. Frames in Big Sur take 19 to 28% less time. [Timings](records/runs/california-worn-road/README.md#speed), [pictures](records/runs/california-worn-road/README.md#towns) and [release checks](records/runs/california-worn-road/README.md#release-checks) are in the record. Route, road heights and saves are unchanged.

Next, in the order a player notices them: a hard-edged speckle where the rock meets the sand on the slope at Esalen, the wide empty strips between the highway and the first houses in Santa Barbara and Goleta, and the rest of the way to 60 frames a second in Big Sur.

## Open Coast · 1 January 2027

The preceding [playtest](records/runs/california-open-coast/README.md), `v-a87880014391`. It replaces the white ground around Vandenberg with a public 2012 flight and steps the hillside houses of Malibu down their slopes. It also replaces 73 broken height readings along the coast, one of which stood as a pyramid in the sea by San Simeon. Scripts, road surface, lanes and saves are unchanged. All [release checks](records/runs/california-open-coast/README.md#release-checks) are accounted for, and the [whole road](records/runs/california-open-coast/README.md#the-whole-road-at-normal-speed) has now been driven at normal speed in the browser in three parts. The next visible gaps are the plain look of the towns between Ventura and Pismo, the same building styles everywhere and the frame rate, which is near 30 on the M2 Air from Esalen to Point Sur and lower on the Golden Gate Bridge.

## Golden Hour · 1 January 2027

The preceding [Golden Hour playtest](records/runs/california-golden-hour/README.md), `v-4c5e307dfbc1`, remains available as a separate offline installation. Its [release checks](records/runs/california-golden-hour/README.md#release-checks) are recorded. With driving assistance, the car now offers a 90-minute in-game rest at Pismo after it has charged. Press G within eight seconds to leave early. The traveller still wakes at 8:06 am. In the accelerated whole-day check the sun was 3.89° above the horizon when the car passed the Bixby viewpoint. The Incline start reached it with 1.34° of daylight left above the horizon. The [playback instructions](places/bixby/README.md#the-through-drive) cover both routes and the direct starts.

## California Journey · 1 January 2027

The preceding [playtest](places/bixby/README.md#the-through-drive), `v-430ef6a8cc52`, covers the guest room on Dewey Street, breakfast, the California Incline, the coast, Fort Point and the hotel on Bush Street. The offline copy is installed separately. Press G to drive with assistance, U to keep the road clear of panels and C to change camera. The left and right arrows turn the view. There are nine optional starts in the car. The new one at `?drive=night` begins on Nob Hill.

The [release record](records/runs/california-evening/README.md) includes six Chrome runs at two pixel densities, a save upgrade from the preceding private build, all 41 native cases after the recorded timeout rechecks and keyboard-only walks through the café and hotel. The [long browser test](places/bixby/README.md#playback-evidence) uses those same walking controls at both ends of one drive. Short runs and the accelerated simulation cannot establish its wall-clock duration. Some small coastal towns, roadside services and interiors are still approximate. Shader compilation and a change of survey can interrupt motion.

## Evening drive candidate · 31 December 2026

The [evening build](records/runs/california-evening/README.md) uses Atum World `82b82058`. The far end of the Golden Gate Bridge follows the measured bend into Marin. Point Mugu has a continuous shadow at low sun. Lit rooms and a wider dipped beam guide the car down Nob Hill. The new `?drive=night` start covers the final 425 m to the hotel. It has its own save.

The package is built and checked against its source. The two coastal browser runs passed ten assertions each, including the moving shadow test. The native crossings passed 323 checks. At this checkpoint the full release suite is running. The long browser drive will follow. Keep the earlier installation available during validation.

## Private playtest v-d748b44cc8b6 · 31 December 2026

The private browser link and the new full offline package are ready for playtesting. Use `?drive=mugu` for the rock cut, `?drive=sunset` for the Bixby approach, `?drive=coast` for the whole highway or the plain address for the story. [Point Mugu, the earlier save, frame times, load sizes and the full route](records/runs/california-through/README.md#the-point-mugu-drive). The release passed all 41 native cases and 196 browser assertions after the documented retries. First loads and the slower tail of the moving frames still need attention. The long normal-speed browser test is separate from these results.

## California playtest · 31 December 2026

The [current route](places/bixby/README.md#the-through-drive) links the guest room and breakfast, the California Incline, Malibu, Point Mugu, Big Sur and the Golden Gate Hotel in San Francisco. The latest [accelerated run](records/runs/california-through/final-journey.txt) covered 738.908 km on the odometer and 105.94 m on foot. It used one press of G to reach the café, then a second after breakfast. The guest entered free roam after checking in and walking upstairs. Malibu, Point Mugu and the detailed Big Sur sections have denser surveys. Several intermediate towns and turnouts are still simplified. The complete offline installation includes detailed terrain parcels kept outside Git.

The [lab record](records/runs/california-through/README.md#the-point-mugu-drive) includes the recovery check for an unavailable road. The game now fetches a detailed stretch before its surface scans. Labels follow the district as the car travels, with service suggestions in the current direction. The Atum World pin remains `cdf9ef07` from [#138](https://github.com/anka-ventures-labs/atum-world/pull/138).

## The full day on one save · 31 December 2026

[From the bed to the window](records/runs/california-through/door-to-door.txt) passed without ride-ahead or rescue on the MacBook. The new run follows both pedestrian routes, buys and eats breakfast, covers 738.908 in-game km through Santa Monica, Big Sur and San Francisco, checks in and enters free roam. It uses the same accelerated driving loop as the direct Incline test. The town clock and the last movement into a charging bay were corrected as a result. See [the player controls](places/bixby/README.md#the-through-drive) and [the verification record](records/runs/california-through/README.md).

## Point Mugu and the coastal grade · 31 December 2026

The next drive build adds a sunset start at `?drive=mugu`. It uses 20 higher-resolution coastal surveys and 17 lane observations covering 271 km, with 129 km changing width class. A person can travel the same route or begin at the rock without disturbing a different save. The [survey notes](places/bixby/sources/through/README.md#local-relief-and-through-lanes) explain which parts of the landscape still depend on judgement.

The road data and the browser build passed all 618 packet checks, 1,427,630 car placements, service and parking approaches, and the two display-density runs from the Incline through the Point Mugu test. The assisted run, story and offline release are checked independently. Keep the earlier working preview available until the final app checks are complete. The engine pin is the landed commit cdf9ef07 from Atum World #138.

## Playable on the coast and offline · 31 December 2026

The current private preview and extracted browser package include the assembled California journey. Use [the direct starts](places/bixby/README.md#the-through-drive) or begin in the guest room. Both the public game source branch and the shared engine commit are backed up. The release candidate corrects the Cross Creek bend, reserves a safe starting position at highway forks and brings Malibu's parking and pier with the coast. The [test log](records/runs/california-through/README.md) distinguishes the full simulated journey, per-metre checks on the revised line and individual browser starts. Full regression and review of the game changes are in progress. No public game deployment.

## The Incline to the Golden Gate Hotel · 31 December 2026

[Start the coast](places/bixby/README.md#the-through-drive) with `?drive=coast`, or start at Dewey Street without a query. The updated private preview uses the two-metre Malibu inset, measured tree crowns, the pier and its car park, and 206 registered USGS ground pictures including the compact alternative. One press of G at the Incline took the car 730.213 km to the hotel with no rescue or skip in an accelerated simulation. The browser first chapter passed on its own. [See the actual views, costs and limits](records/runs/california-through/README.md). The shared renderer and parking changes landed in [Atum World #137](https://github.com/anka-ventures-labs/atum-world/pull/137). The latest lamp and reflector changes, cold-start recording and aggregate regression checks are still being verified.

## Driving from the Pacific Coast Highway to the hotel · 31 December 2026

One continuous accelerated run with driving assistance reached the Golden Gate Hotel after 729.466 km and 205 sections with no rescue. The next revision puts the [Malibu Pier](places/bixby/sources/through/malibu_landing/README.md) on the corrected coastal survey. Take the `?drive=malibu` link for the approach, stop safely, leave the car and walk between the bollards to the end. A return through the journal requires the Malibu stamp. [Route and visual evidence](records/runs/california-through/README.md). The first drive and the subsequent registration check used different revisions. Further work includes the richer hill colour, browser warm-up, the revised long run and the remaining regressions.

## California by road · 31 December 2026

The through-drive branch links all three chapters. The optional N shortcut remains. [Controls, bookmarks and status](places/bixby/README.md#the-through-drive) and [measurements](records/runs/california-through/README.md). The 82.5 km detailed survey is restored and its grade and seam checks pass. The long road uses real geography at reduced detail. A mapped arrival does not imply an explorable attraction. Outstanding work includes individual venues, denser roadside detail, shader hitches and integrated regression checks.

**29 December 2026.** The car crossed the Willow Creek and Gorda join both ways with 27 cars in the northbound run. A saved trip reopens in Gorda on its own when parked beyond the 1,200 m preload radius. The test now looks for a lane inside that stretch and confirms its distance from the join. Gorda’s survey origin is close enough to request Willow Creek, so the old fixture also loaded the neighbour.

**29 December 2026.** The [Big Sur drive](docs/coast-south.md) continues south across Willow Creek to Gorda. Seventeen installed stretches cover 82.5 km by the lane survey. Use the private Gorda runtime pack with the Git assets, or rebuild it from the measurements and recipe.

**29 December 2026.** The combined browser recording added 119 programs across four Chrome runs. The 130,188-byte compressed list covers 898 programs. Story checks passed 52/52 twice and road checks 28/28 twice, at 1× and 2×. See [the recording and its limits](docs/story-slice.md). The MacBook measurement is outstanding.

**29 December 2026.** The [Next stop line](docs/next-stop.md) connects the room at Dewey Street to a photograph for Ellis at the Golden Gate Hotel. The sign follows the lanes and shows the next turn. The road journal keeps local pictures. The first pass joins the eight playable stops of the preview, including breakfast, to the story. The nine surveyed replacements for the remaining stops follow the coastal road work.

**29 December 2026.** [Breakfast and the open window](docs/hands.md) work with both playable people from Atum World. A receipt, a seat at the table, and the portions left in the cup travel with a save. Press Q to order at the counter, E to sit, 3 to eat, 4 to sip, J to roll down the window and K to rest the arm. The sign and journal are the next integration.

**29 December 2026.** The browser prepares shaders for the saved place and hour and can report progress while it waits. The shared planting loader accepts an early visit during model loading. See [first visit](docs/story-slice.md#first-visit-and-a-return-at-dusk--29-december-2026). The next step is to connect food, seats and the car window to the journey.

**29 December 2026.** All fifteen Highway 1 stretches can load their own planting and road edges. The engine now asks for the next landscape early and cancels unfinished work when a player leaves. See [the streaming notes](docs/story-slice.md). The next integration is the first-visit shader work.

**29 December 2026.** The survey and parking fixes now reach Bubuey's. [The street review](docs/story-slice.md) lists measured and inferred details and the five tight movements the shorter cars cleared. The full installed road passed 175 story checks and 59 save checks on the preceding town merge. Highway 1 planting and verge streaming are next.

**Read [release one](docs/release-one.md) first:** the owner's word of 29 December 2026 on where the real place counts, the "next stop" line, the small actions, and what is missing before somebody else can play.

## Road journal · 29 December 2026

The story's photo album is local to each trip. P pauses to browse, Shift 6 frames a view and 7 takes a photo. Completed stops earn a stamped photograph. The journal keeps 32 pictures and protects stamped ones. Clearing the site's data removes the photos. Existing saves open without invented pictures.

## Street directions · 29 December 2026

The car sign reads 2.1 miles from Dewey Street to Bubuey's and 3.3 miles from the café to the California Incline. G and the sign both aim for the venue's marked bay or the checkpoint. Arrows and feet appear in the last 160 m before a turn. Arrival within 160 m takes precedence. Walking and Highway 1 keep their own signs.

**Then the [handoff of 29 December 2026](docs/handoff-2026-12-29.md):** it records the checkpoint and has the owner's directions, the six branches with their next command, known faults and open questions.

## Houses from 2,140 to 2,560 m · 29 December 2026

On the owner's links (PR #119). 63 more, 433 from Dewey Street on; 55 MB before one can play. The last 850 m to Bubuey's are drawn on `feat/dewey`, not yet driven.

## Houses from 1,710 to 2,140 m · 29 December 2026

On the owner's links (Atum World #110). 83 more houses and blocks of flats, 370 from Dewey Street on; every stretch in fewer pieces. From 2,140 m to Bubuey's at 3,410 m still plain houses.

## A start of 55 MB, and houses, shops and offices to 1,710 m · 29 December 2026

On the owner's links (Atum World #108, #109). 287 houses from Dewey Street on, and 61 shops, offices, halls and flats of the town as blocks on their outlines. One can play after 55 MB instead of 70. Shop fronts, paint and names are invented; outlines and heights measured. Figures in [the log](DEVELOPMENT_LOG.md).

Known: the first visit stutters while macOS makes the shaders; 2.0 GB after the story, 2.6 on the MacBook's sharp screen.

| At work | Who | Where |
| --- | --- | --- |
| The houses from 2,140 m to Bubuey's, the last stretch, and a look over the whole way | Opus | feat/dewey |
| Highway 1: plants, rails and verge, then its colours | Fable | feat/highway-alive |
| The first visit: measured, then made smooth; shader programs of places left | Neon | feat/programs-and-screens |

## Houses from 850 to 1,280 m · 28 December 2026

Branch `feat/the-town-3` (Atum World #107). 122 more houses, 265 from Dewey Street on, among them a court of 41 bungalows that reads as one estate. Data only. 70 MB before one can play. Measured on the owner's MacBook too, on its sharp screen: [the log](DEVELOPMENT_LOG.md).

Known: from 1,280 m to Bubuey's still plain houses; a first visit stutters on Dewey Street and at some places for up to 2.8 s while macOS makes the shaders; from the second on it is smooth, on the MacBook too.

## Houses from 420 to 850 m · 28 December 2026

In main and on the owner's links (PR #114, Atum World #105). 114 more houses out of the laser survey as a parcel of its own that is fetched on the way, and the first 66 again with porches, window groups, blades on the lawns, planted strips and drives of two wheel tracks. A parcel that arrives broken is fetched again, one that is left half-way is given back. 43 + 31 checks in Chrome, no errors; the figures are in [the log](DEVELOPMENT_LOG.md).

Memory (`feat/lighter`, Atum World #106): packed files are not held twice. Footprint 2,001 MB after the story, 1,901 on Highway 1.

| At work | Who | Where |
| --- | --- | --- |
| The houses from 1,280 m to Bubuey's, one stretch after the other | Opus | feat/dewey |
| Highway 1: plants, rails and verge within 50 ms and 60 MB, then its colours | Fable | feat/highway-alive |
| 56 MB before one can play, smaller textures; then shader programs of places left, and sharp screens | Neon | feat/textures-smaller |

## The first 300 m of town · 28 December 2026

Branch `feat/the-town` (PR #113, Atum World #104). From Dewey Street along 23rd Street stand 66 houses out of the laser survey, with roofs as they are, gardens, hedges, drives and trees, and they stop feet and wheels. The car that drives itself leaves the drive the short way. 41 + 31 checks in Chrome, no errors; no picture over 33 ms on Dewey Street, three of up to 583 ms at the start in the room; 70 MB before one can play, which is the limit; footprint 2.0 GB after the story, still too much.

Known: pavements and pale walls too white, walls with few windows, lawns without blades; invisible remains of the old houses in gardens; from there to Bubuey's still plain houses.

| At work | Who | Where |
| --- | --- | --- |
| Whites, walls and lawns of these 300 m, then the houses to Bubuey's | Opus | feat/dewey |
| Highway 1: plants, rails and verge within 50 ms and 60 MB, then its colours | Fable | feat/highway-alive |
| Memory: packed files that are not held twice, measured before and after | Neon | feat/one-trip |

## From breakfast to the sea · 28 December 2026

On the owner's links and in main (PR #112, Atum World #103). Bubuey's leads on over real streets: Olympic Boulevard, 14th Street, Santa Monica Boulevard, Ocean Avenue with Palisades Park, down the California Incline to Pacific Coast Highway with the bay, the pier and the mountains. One can drive all of it or let the car drive; `N` and "Start here" set the car into its lane. 40 + 31 checks in Chrome, 16.7 ms a frame; footprint 2.07 GB after the story, which is still too much. Figures in [the log](DEVELOPMENT_LOG.md).

Known: plain box houses, no people or trains, squashed short fan palms and dark ground at the rim of the park, stripes at two crossings some decimetres off, no lowered kerbs. After the highway's first kilometre the way to Malibu is still a jump.

## Four views and somebody to be · 28 December 2026

In main (PR #111, Atum World #101 and #102). `C` or `V` goes through chase, wide, hood and driver's seat in the car, over the shoulder or one's own eyes on foot; the key stands on the screen. The traveller is seen in the room, on the way, at the car's door and at the wheel; `8` changes to the other one. The save keeps views and traveller. [How it works](docs/views.md), [the figures](docs/traveller.md).

Measured in Chrome on the M2 mini: 34 story and 31 Highway 1 checks, no errors; 16.7 ms a frame, 95% 16.8; three pictures of 117 ms between the room and 46 m, at most 67 ms at Fort Point, 100 ms on Bush Street after 500 ms of curtain. Footprint of tab and graphics 985 + 985 MB in the story, 933 + 901 MB on Highway 1. 66 MB before one can play, 835 MB in all. Seven shader programs of the story were not made beforehand. Headless: story 142, saves 55, trip 53, pull_in 22. Not measured: the MacBook, Safari, Firefox.

Known: with the car parked against the house the chase view stands close over the rear window until one pulls out. The town between Dewey Street and Bubuey's still has plain houses.

| At work | Who | Where |
| --- | --- | --- |
| Houses, gardens and trees of the town, the first 300 m from Dewey Street before the rest | Opus | feat/dewey |
| Highway 1 alive on 15 stretches: plants, verge, rails, colours | Fable | feat/highway-alive |
| The long picture at 46 m on Dewey Street; what fills the memory at the start | Neon | feat/one-trip |

## Fort Point review candidate · 28 December 2026

The local review branch keeps older city saves playable on Long Avenue and lets a road shed its landmarks, parcel and materials on departure. The web export avoids sending the three Bush Street cars' light copies twice. See [the review notes](docs/story-slice.md#fort-point-transition-review--28-december-2026). These changes still need the coordinating release's browser check.

## All of Highway 1 that is built, and Fort Point's second pass · 28 December 2026

Branch `feat/the-coast-alive`, with Atum World #100. All 15 stretches of Highway 1, 75 km from Plaskett Creek to Bixby Creek, are in the page, at most two of them in memory at a time. The car on autopilot (`G`) pulls in by itself to charge, eat, drink or rest at 61 real places out of OpenStreetMap, and drives on. Fort Point has scanned rocks, the sea wall with its chain, trees and parked cars. A page can be laid with its packed files alone (`publish.mjs --lean`), a third of the room, and what did not change is not sent again.

Measured in Chrome on the M2 mini (page of 28 December, 11:26): 29 story and 31 Highway 1 checks, no errors, no shader missed. 16.7 ms a frame, one of 117 ms at 46 m on Dewey Street; Fort Point at most 67 ms, Bush Street 550 ms behind the curtain. Footprint of tab and graphics 1,023 + 970 MB in the story, 885 + 924 MB on Highway 1. 63 MB before one can play, 833 MB in all. Not measured: the MacBook, Safari, Firefox. In the pictures the hills of Highway 1 are still bare and partly orange: that is Fable's next batch.

Astra reviewed the batch twice: seven faults, then six more, all mended with tests that failed before (a jump that froze the browser for good, one that stayed 45 s behind the curtain, a save set down in the wrong place, ground taken away under the player, needs that no stop could serve).

| At work | Who | Where |
| --- | --- | --- |
| Berkeley Street to Ocean Avenue, the California Incline and the coast to Malibu Pier (22.3 km) | Opus | feat/dewey |
| Highway 1 alive: scrub, trees, verge, rails, then the colour of green, sea and banks by photographs; Bixby first, then 14 stretches | Fable | feat/highway-alive |

## The way to breakfast is furnished, and the bridge is real · 28 December 2026

Branch `feat/to-the-bridge`, with Atum World #99. The streets from Dewey Street to Bubuey's have their poles and wires, lamps, signals, signs, 212 parked cars and the bridge of the I-10, from the laser survey and the map. The last stop before the hotel is Fort Point below the Golden Gate Bridge: the road down Long Avenue, the fort, the sea wall and the bridge from the laser survey, where a model street stood. One arrives facing the bridge, and at Bubuey's the car faces the café.

## The trip is alive · 28 December 2026

On the owner's links, with Atum World #98: the clock, food, water, restroom, rest, battery and purse of the older game run by its own numbers. Bubuey's serves, the car is charged at stops, `T` lists the stops, older saves are kept. The way to breakfast has trees, hedges and garden walls where the county's laser saw them; Bush Street has brick, plaster and scored pavements, the hotel its carpet and pictures.

Measured on the mini in Chrome (28 story and 16 Highway 1 checks, no errors): 16.7 ms a frame, 61 MB before one can play, tab and graphics 1.9 to 2.0 GB by `footprint`. On Bush Street no picture takes longer than 33 ms once the curtain has lifted; on the way to breakfast one took 117 ms. Headless: 131 story, 31 trip and 43 save checks. Not measured: the MacBook, Safari, Firefox; the sounds by ear.

## The trip has its real end · 28 December 2026

In main (PR #107, Atum World #97) and on the owner's links: the story ends on Bush Street in San Francisco, through the hotel's door to the desk and up to the room. The café is heard at work. Highway 1 in the browser needs about half the memory: tab and graphics 1.8 GB by `footprint` where it was 3.4, the story part 1.9 where it was 2.5 (Chrome on the mini, ordinary screen). 16.7 ms a frame, 53 MB before one can play. Without a line the game says so after nine seconds and keeps the trip.

## The story's first morning can be played · 27 December 2026

In main (PR #104): one wakes in the guest room on Dewey Street, drives 3.7 km of real streets and has breakfast at Bubuey's, in a browser. [How it is run and checked](places/bixby/README.md#the-story). After breakfast the legs are still labelled cuts (`N`) as far as Fort Point and the hotel's desk, which stand on a model street.

| At work | Who | Where |
| --- | --- | --- |
| Poles, wires, lamps, signs and parked cars on the way to breakfast, then the I-10 bridge | Opus | feat/dewey |
| The car pulls off the road into a stop and all 15 built stretches of Highway 1, 75 km, in the page (done, Chrome 75 km measured) | Neon | feat/one-trip |
| Golden Gate Bridge and Fort Point | Fable | feat/golden-gate |

Next in [the plan](docs/end-to-end.md): the Incline and the coast to Malibu (5, 9), the Golden Gate Bridge with Fort Point (11).

Measured on the mini in Chrome: 16.7 ms a frame, 72 MB before one can play. Tab and graphics together were written down as 557 MB, which left out what macOS had compressed: by `footprint` it is about 2.2 GB. Not measured: the MacBook, Safari, Firefox. Before a public release: read the county's terms for house outlines, and decide where it is hosted.

## The older game's screen is back · 27 December 2026

Branch feat/panels. [Status bar, map, guide with photographs, speed and buttons](docs/godot-interface.md) as in the older browser game, made as shared panels in Atum World. [The plan for the whole trip](docs/end-to-end.md) is written and reviewed.

At work beside it: less memory in the browser (Neon), and slice 1 of the plan, the whole story from waking to the hotel's desk with labelled cuts (Neon, branch feat/story). Next after that: one real stretch of road in a browser tab, and the two joins of the road, before any large batch.

## The whole trip, begun · 27 December 2026

The owner decided the story: as in the older browser game, one wakes up on Dewey Street, has breakfast at Bubuey's and drives to San Francisco, to the Golden Gate Hotel at 775 Bush Street and the bridge. First the whole of it playable, then true to the real places. The sweep every 90 minutes is on again. Branch feat/dewey-to-sf has the first two repairs: no clicking, and steering as quick as the older game's. Next: the plan (`docs/end-to-end.md`), less memory in the browser, then the first slice through the whole story.

**Built since:** the first place, [Dewey Street](places/bixby/STATE.md#the-storys-first-place), room and bend of the street, on branch feat/dewey. Next it is put into the story in place of the block shell.

## The browser's open list, taken up · 27 December 2026

The owner saw rings on the road toward a low sun and asked for everything on [the open list](docs/review-browser.md). Branch feat/browser-picture, Atum World #88 merged and pinned. The rings, a grey sky, black poles and a violet shade are gone, and a test holds eight views against the full game. The game arrives over a line that breaks, an update leaves whoever plays alone, trips are safer, and a new trip asks where to go. Astra looked at the finished batch, said hold, and its twelve findings are repaired.

Not reached: under 100 MB before one drives (89 for the game, about 140 with road and people), and 10 s without movement at the start. Not a matter of the browser: plain walls and empty pavements, which are the next work on the place.

Waiting for the owner: is it smooth, does anything look wrong? Bixby: is the surf right, any bridge bumpy? A Malibu morning with a light story or a free day? Where is it hosted for others?

## Malibu plays in the MacBook's browser · 27 December 2026

The owner decided: the game goes out through the browser, runs on the player's computer, and has an app as an optional download, all from one Godot project. [All of Malibu](docs/godot-browser.md) now runs in Chrome and in Safari's engine on the owner's MacBook, mostly at 30 frames a second, and looks nearly like the full game. The road comes while one drives. Branch feat/browser-build, the engine's half is Atum World #86, merged and pinned.

Since then, on feat/browser-lighter: stretched trees and white cars repaired, trips kept safe, and [Astra's review of everything](docs/review-browser.md) with what is still open, in order.

Waiting for the owner: does it feel smooth, does anything look wrong? And who else may open it, and from where: nothing is hosted for others.

Next: less than 100 MB before the start (106 now), the 12 s in which nothing moves, then touch, Firefox and Windows. After that the Malibu morning, once the owner has chosen between a light story and a free day.

## Paused at a checkpoint · 27 December 2026

The owner asked to pause. The sweep every 90 minutes is switched off. Everything finished is on main here and in Atum World.

Last batch: branch feat/hedges, the engine's half is Atum World #85. [Real hedges and front walls](docs/godot-hedges.md) stand before the beach houses instead of green boards. Merged there as 30c44845 and pinned. It has not had a second review, and its cost in a frame has not been measured.

Waiting for the owner: do the trees look right when driving past, above all their colour? On the road to Bixby, does the surf look right, and does any bridge still feel bumpy? No further stretches of that road until then.

The reversing camera moved to Atum World with it. The scripts of the owner's Mac are in [records/workshop](records/workshop/README.md), and [BACKUP.md](BACKUP.md) says where else things lie.

Next when work goes on: a review and the cost of the hedges, the same for the hill side, roofs from the photograph of January 2025, and the names of streets on the arms of the masts. Then a whole drive and walk to judge the slice as the owner would.

## Malibu's kerbs · 27 December 2026

Branch feat/kerbs, the engine's half is Atum World #84, merged and pinned. All native suites pass. The highway has [real kerbs, gutters and pavements](docs/godot-kerbs.md): red and yellow where they are, and lowered where one drives in, by the photograph of January 2025. The yards' entrances moved there. The browser's sandy slabs are gone.

## Lights, lamps and people who cross in Malibu · 27 December 2026

Branch feat/signals, the engine's half has the same name in Atum World. The highway has [its real traffic lights and street lamps](docs/godot-signals.md), read off the photograph of January 2025. Everybody drives about 45 mph, as posted, and stops at red. One presses a button to cross, and so do people who walk by.

Next: kerbs, entrances and roofs from that photograph, and the names of streets on the arms of the masts.

## The real surface of Malibu's highway · 26 December 2026

Branch feat/real-road, the engine's half is Atum World #82. The highway [carries its real patches, dark lanes and painted words](docs/godot-road-surface.md), read off a photograph of 7 cm a pixel from January 2025. The rain on it looks like rain, and far trees have the same haze as the hills.

Next: what else that photograph shows better than the older ones: kerbs, entrances, yards and roofs. Then the speed at which the car drives itself in town, and signals at the crossings.

## Yards before Malibu's shops · 26 December 2026

Branch feat/shop-yards, the engine's half has the same name in Atum World. Where the shops of the hill side stood behind fences and bushes there are [31 yards, forecourts and driveways](docs/godot-yards.md) now, as the aerial photograph shows them, with cars in some of their 142 stalls. One drives in at 33 places and walks up to the windows.

Next: goods behind the windows, once Atum World has pictures of some, and what is left in [the hill side's known gaps](docs/godot-hillside.md#known-gaps).

## Lit shops on Malibu's highway · 26 December 2026

Branch feat/lit-shops, the engine's half has the same name in Atum World. The 79 shops on the hill side [have names over their windows](docs/godot-hillside.md#shops), all invented, in letters of six free fonts, and none twice in sight of itself. In the evening most of them are lit, and lit windows of shops and homes light the pavement, hedges and cars before them.

## Malibu's real trees · 26 December 2026

Branch feat/real-trees, the engine's half is Atum World's feat/surveyed-trees. [13,296 trees](docs/godot-trees.md) stand along the highway where the laser survey of 2023 saw them, as high and as broad, in the greens that they have in the photograph of 2022: palms by the villas, street trees, hedges, the blue gums on the ridge. The browser's trees and its palms along the kerb are gone from this drive. Which kind a tree is, unless it is a palm, is a guess.

The hills no longer flash green now and then: a fault of the bush cards that was there before.

The game is on Atum World's present state again, some fifty merges further.

## The real houses on Malibu's hill side · 26 December 2026

Branch feat/hill-side, the engine's half has the same name in Atum World. [202 shops, inns, flats and villas](docs/godot-hillside.md) stand across from the beach now where they really do, with their heights and roofs out of the survey, and with them both sides of the highway are measured. The long repeated blocks of the browser game are gone from this drive. Their fronts are invented in the manner of the place.

## The real houses along Malibu's beach · 25 December 2026

Branch feat/beach-fronts. [120 houses between the highway and the sand](docs/godot-beach-houses.md) have their real places, heights and roofs out of public surveys, and invented fronts in the manner of the place. They cost no more than the blocks before them. The engine's half is Atum World's `tools/houses` and `fronts/`.

Next: the trees that the same survey shows, the houses on the hill side with the same tools, and people who walk along the water once Atum World's #24 is there.

## Malibu's highway at its true width · 25 December 2026

Branch feat/true-width. [Pacific Coast Highway is 25 m wide now, as it is](docs/godot-highway.md), with four lanes, one to turn from, its real markings, and 341 cars parked where a photograph shows them. The engine's half is Atum World's `tools/measuring/kerbside.py` and `streets/lot_cars.gd`. Trips saved on the narrow road go on.

Native scenery has to be baked again: the strip beside the car park changed, and the build refuses an older one.

Next: the garage fronts and driveways on the sea side, which make up most of what one passes there, and the houses, which look too much alike.

## A summer's day on Malibu's beach · 24 December 2026

Branch feat/beach-day. The beach had been empty. Now [162 people, their parasols, chairs and towels are where an aerial photograph of 2010 shows them](docs/godot-beach-day.md), and eleven are on the pier. They come and go with the hours and stay away in the rain. The engine's half is Atum World's `people/gathering.gd`, `props/beach.gd`, `tools/measuring/scattered.py` and six people who sit. Malibu takes the engine's present state with it, the first time since the road to Bixby Creek was built.

Next: people who walk along the water, once Atum World's #24 is there, their voices, and the lifeguard tower, the attendant's kiosk and the bins on the pier, which the same photographs show.

## The road from Bixby Creek to Malibu · 26 December 2026

Highway 1 goes on south from Bixby Creek past Point Sur, through Andrew Molera State Park and between the redwoods of Big Sur, past Nepenthe, below Partington Ridge, past McWay Falls, Esalen, Big Creek, the rock shed at Rain Rocks and Pacific Valley to Plaskett. That is 75 km, driven without a stop, by hand or by the car itself. The owner asked for the road between the two places. It is 476 km, cut into some 100 [stretches](places/bixby/README.md#a-road-of-stretches), and
fifteen of them are there. All after the first were made by tools. What cuts, builds and plays such a road is in Atum World's `onward`. [Where it stands and what is missing](places/bixby/STATE.md).

The game data of the first three lie in this repository, those from Molera on in the owner's Google Drive, listed with their hashes in `places/bixby/store.json`. All of it would be some 5 to 7 GB. Without the store the game runs and the road ends at Molera.

Needles, leaves and ferns lie below its trees, and a saved game begins in its own stretch without building the ones before (branch feat/quick-start, the engine's half is its #57).

Nepenthe is the sixth stretch (branch feat/nepenthe, the engine's half is its #61). With it the road is read out of two summers of photographs, and Molera and Big Sur were built again that way: the bridge over the Big Sur River had stood up to 7 m beside its place.

The houses along it are the real ones since branch feat/big-sur-houses (the engine's half is its #65): their roofs and heights out of laser points for 353 of 482, two measured by hand, stock houses for those under trees. Walls, windows and paint are invented in the manner of the place.

Partington is the seventh stretch (branch feat/partington, the engine's half is its #68). It brought round houses, concrete bridge decks and bushes that lie along a slope, on all seven.

McWay is the eighth stretch (branch feat/mcway, the engine's half is its #70). It brought a waterfall out of a survey, with its sound, and beaches without a forest floor. Esalen is the ninth (branch feat/esalen, the engine's half is its #71 and #72). It brought a swell that turns towards the shore, for all of them, freed three bridges from the ground that had filled their canyons, and took the dips out of the highway at the ends of five. Big Creek is the tenth (branch feat/big-creek, the engine's half is its #73). It brought a bridge of two whole and two half arches after its engineer's own drawing, and took trees off bare rock on all ten.

Next: stretch after stretch.

## Bixby Creek, the second stretch · 24 December 2026

One drives, or is driven, over the bridge between surveyed hills with their real trees. Cars stand in the turn-outs where an aerial photograph shows them, and visitors where it shows small dark figures. One hears the sea along its real shore, and the birds of the region. [Where it stands and what is missing](places/bixby/STATE.md). The owner can play it on the tailnet. The engine's half is in Atum World since its #39.

Next: the way here from Malibu. Malibu does not need the new engine, but has to be checked with it before it takes it.

## Real sand and beach plants · 24 December 2026

Atum World's half landed as #36. [Footprints, ruts and ripples are scanned](docs/godot-sand.md), and beach bur and sea rocket from photographs stand where the dunes had brown spikes. [Evidence](records/runs/engines/sand/README.md).

Native scenery has to be baked again: `sand_plants.json` marks it, and the build refuses an older one.

Next: the attendant's kiosk and the beach steps beside the car park, then the flaws listed under [the car](docs/godot-car.md#still-wrong), mouths and expression, and the remaining browser activities. The app on the MacBook is still 0.4.0. The owner wanted this build on the tailnet instead, where [it plays in a browser](docs/godot-stream.md).

## The car park beside the pier · 24 December 2026

Landed as #67, with the shared half in Atum World #35. [The car park](docs/godot-car-park.md) between the road and the boulders is there, measured, with parked cars, and one can drive through and walk in it. [Evidence](records/runs/engines/lot/README.md).

Native scenery has to be baked again: `roomForLot` marks it, and the build refuses an older one.

The sand and dune grass that were next here are done, see above.

## Playing on a phone · 24 December 2026

Landed as #66. The browser game has [controls for fingers](README.md), checked in an emulated phone only: how fast a real one draws it, and whether its memory holds the 67 MB script, is not known yet. It is the browser game, so the newest work on the native Malibu is not in it.

## The coast's real heights · 24 December 2026

Landed as #65. The beach, the waterline and the seabed are [measured](docs/godot-coast-heights.md) and the sea lies 5.2 m under the road, as it does on average in Malibu. 734 of 736 measured boulders show. [Evidence](records/runs/engines/heights/README.md).

Native scenery has to be baked again once more: `coast.json` marks it, and the build refuses an older one.

The parking lot that was next here is done, see above.

## Boulders where they really lie · 24 December 2026

Landed as #64, with the shared half in Atum World #32. The invented reefs are gone and [675 stones](docs/godot-boulders.md), 734 since the heights, lie in their real places, mostly a bank beside the pier. Any place in reach of a laser survey can have its own with the shared tools. [Evidence](records/runs/engines/boulders/README.md).

Native scenery has to be baked again once more.

The heights that were next here are done, see above.

## Real pumps and charging posts · 24 December 2026

Branch feat/forecourt. The engine's part landed as Atum World #31. The Moonbucks forecourt has [a petrol pump and a charging post built from measures of photographs](docs/godot-forecourt.md), a cable that hangs and lies, and light under its canopy. Any place gets them from the shared assets. [Evidence](records/runs/engines/forecourt/README.md).

Native scenery has to be baked again once: a `MALIBU_CACHE` from before this day still holds the boxes.

Next: the flaws listed under [the car](docs/godot-car.md#still-wrong), mouths and expression, and the remaining browser activities. The app on the MacBook is still 0.4.0, without the real cars, their drivers and this.

## People at the wheel · 24 December 2026

Branch feat/driver-fit. The engine's part landed as Atum World #30. [Nine people drive the other cars](docs/godot-traffic.md#people-at-the-wheel--24-december-2026), and one sees them through clear glass. Any place gets
them by adding one shared asset. [Evidence](records/runs/engines/drivers/README.md).

Next: the same as below. The app on the MacBook is still 0.4.0, without the real cars and without drivers.

## Real cars on the road · 23 December 2026

Atum World's side landed with #29. The other cars on the highway are [six real ones](docs/godot-traffic.md#the-cars--23-december-2026) in place of one hand-made shape. Five are models that their authors share, taken in by a new tool of Atum World's, so any place can have them. [Evidence](records/runs/engines/road-cars/README.md).

Next: the flaws listed under [the car](docs/godot-car.md#still-wrong), scanned small props, mouths and expression, and the remaining browser activities. The app on the MacBook is still 0.4.0, without these cars.

## Malibu on the shared parts · 23 December 2026

Branch feat/shared-car, pinned at Atum World main after #28. Malibu's car, mirrors, wipers, wet glass, lamps, photographs and steps are Atum World's, and [its own copies are gone](docs/atum-world.md#what-moved-and-what-is-still-only-here--23-december-2026). The views look the same but for slightly cooler rain. The owner builds Hanoi in a separate repository from Atum World's starter.

0.4.0 is checked and installed on the MacBook.

Next: the owner plays 0.4.0, then the flaws listed under [the car](docs/godot-car.md#still-wrong) and the remaining browser activities.

## A real car, real sound and never stuck · 23 December 2026

Branch feat/real-sources, with Atum World's branch of the same name. The player's car is now [a Model Y measured from photographs](docs/godot-car.md), every sound but the music is [a recording](docs/godot-sound.md), and [nothing leaves the player stuck](docs/godot-recovery.md). [Evidence](records/runs/engines/real-sources/README.md).

Next: the owner is starting Hanoi, so [what is still only here](docs/atum-world.md#what-moved-and-what-is-still-only-here--23-december-2026) moves into Atum World first, proved by a small street built from data. Then small props from scans, the man's seat height (his sleeve sinks into the door while his arm rests on it), the other cars on the road, mouths and expression, and the remaining browser activities.

## First playtest of the coast · 23 December 2026

Landed through #57, with Atum World #13. Everything the owner listed after playing 0.3.1 is [answered here](docs/godot-playtest.md): sky, sea, boats, benches, boarding, cabin, steering, café camera and the missing controls. [Evidence](records/runs/engines/playtest/README.md).

Reviewed, fixed and [packaged as 0.3.2](records/runs/engines/playtest/README.md#the-package), which is on the MacBook in place of 0.3.1. The owner's saved trip loads in it.

Next: the owner plays 0.3.2, then sound recorded on location, the car's outside, mouths and expression, and the remaining browser activities (surfing, fishing, bicycle, meals, roadbook).

## Sharp picture on Retina, and a new MacBook build · 23 December 2026

Branch feat/sharp-picture, stacked on feat/people. The Mac app had drawn one pixel for every four on a Retina screen. It now [fills the panel](docs/godot-sharp-picture.md) with MetalFX for an additional 1.8 to 3.5 ms in four full-quality views, through Atum World's new `display/` module. M3 0.3.1 with the café light, people and this work is installed on the MacBook beside M2. [Evidence](records/runs/engines/sharp-picture/README.md).

Corrected MacBook offscreen means ranged from 19.6 to 29.0 ms at full quality and 12.1 to 21.9 ms in Economy with other work running. The driver's seat was slowest.

Independent review found a mixed-display sizing and rendering regression. Atum World b845931 fixes it and corrects median and p95. It is published and pinned here. A clean build with the signed Mac export passed the native suite, 116 npm checks and the 15 views in both tiers. The 0.3.1 package on the MacBook predates the fix, which matters only with a second, ordinary monitor. The next package carries it. [Review evidence](records/runs/engines/sharp-picture/README.md#independent-review--23-december).

Edges, after the owner played 0.3.1: the upscaler had sharpened stair steps on rails and sea glitter. Full quality now uses 4x multisampling and SMAA, Economy 2x and SMAA, for 1 to 3 ms on the mini. Atum World's panel turns SMAA on by default. [Comparison](docs/godot-sharp-picture.md#smooth-edges). Hidden windows and people are merged on main.

Driver's seat, investigation only: a frame averages 23 to 25 ms on the mini and [the tested mirror and cabin changes gave small or inconsistent savings](docs/godot-sharp-picture.md#where-the-drivers-seat-goes). An earlier note here blamed 8 ms on the sun in the mirrors. The timer had counted two frames as one. Atum World's new `lab/pace.gd` fixes that, the two affected tools use it, and the main Retina modes were measured again.

## Skin, hair, eyes and aprons · 23 December 2026

Branch feat/people, stacked on fix/hidden-window. The players, café staff and pier locals have [skin, hair and eye shading](docs/godot-people-look.md), and staff wear cloth aprons. Normal maps on every person had pointed about 90 degrees the wrong way because the importer invents tangents. Cost on the M2 mini is 1.1 ms with a face filling the view and 0.6 ms on the pier. [Evidence](records/runs/engines/people/README.md).

Reviewed, pinned at Atum World 5843fce, rebuilt and retested. Compatibility and Economy keep the plain path.

Next: landing in order (#10, #54, hidden window, people), then a fresh package for the MacBook. #10 and #54 wait for the owner's approval.

## M3 on the MacBook and hidden windows · 22 December 2026

The [M3 package](records/runs/engines/m3-package/README.md) is rebuilt with the sky, mirror and room work, tested on both Macs without a Metal timeout in either quality mode, and installed on the MacBook beside M2 with its own saves. Portrait captures then exposed black ground after a [hidden window](records/runs/engines/hidden-window/README.md). The fix is in Atum World on fix/hidden-window, stacked on feat/bounce-light, and pinned here on fix/hidden-window. #10 and #54 wait for the owner's approval.

Next: land the room light, then this fix, then people, starting with the player and barista.

## Room light at the café · 22 December 2026

Branch feat/cafe-light. The café and its canopy have [bounced light, real lamp levels and an adapting eye](docs/godot-room-light.md). The system is new in Atum World and the café is one data record. The bounced light costs under 1 ms, the 20 lamps about 3 ms indoors on the M2 mini. [Evidence](records/runs/engines/room-light/README.md).

Review confirmed that Economy and `--no-bounce` now use the two original lamps on Metal. The engine is pinned at the reviewed c6f2bfe on feat/bounce-light. Next: landing, a fresh package for the MacBook test, then people.

## Clear sky and working mirrors · 22 December 2026

Branch fix/mirror-and-clouds. The native cloud map is lossless and captures refresh mirrors after settling. [Evidence](records/runs/engines/mirror-cloud/README.md). Next: café and canopy bounced light, the capture repeatability gap at Carbon Beach, and the MacBook test once that machine is idle with disk space.

## Landing · 22 December 2026

Atum World #9 merged. The pin c0286f0 is on engine main. Wanderlust #51 consolidates the full game stack and the CI workflow from #29. Branch new work from main. Opus leads the visual pass, with Astra reviewing assembled batches. Next: M3 on the MacBook Air, the black parked mirror, the blocky sky above the pier, then café bounced light and materials, then people. See the [development log](DEVELOPMENT_LOG.md).

## Atum World · 22 December 2026

[Atum World](docs/atum-world.md) is the physical simulation foundation for Atum. The GitHub repository retained its ID and owner. Its local folder and Godot resource namespace remain unchanged. The candidate pin in godot/atum-world.lock.json is c0286f0 on feat/atum-world. It landed on engine main on 22 December. Standalone and offline pin tests passed. No engine runtime or save data changed.

Every meaningful improvement should become reusable wherever physically appropriate. Use the [shared playbook](https://github.com/anka-ventures-labs/atum-world/blob/c0286f04853ca6a75b6ea1ab93e09b2777006bf9/PLAYBOOK.md). Record upstream work or a local reason and extraction trigger each cycle. This pass returns a manual world-building and contribution workflow. The pack validation evidence stays local to the game.

The renamed pin has not been packaged. The [signed Mac recheck](records/runs/engines/window-light/atum-recheck.log) passed both architecture sets and Cinematic on the existing window-light package. Balanced still reported Metal timeouts. Keep the twilight experiment opt-in. Next compare repeated same-profile controls before interpreting pixel variance. No scale-out before the owner assesses the complete Malibu slice.
## Moving dusk · 22 December 2026

Both 489-frame runs finished without Metal errors. The exact night control failed in 16 moving frames. The largest single-channel difference was 3/255. Peak frame-to-frame luma changes did not improve on foot or in the car. Keep the existing lighting default. Repeat the same profile twice to isolate render variance before attributing tiny differences to the curve. See [motion evidence](records/runs/engines/dusk-study/README.md) and [reuse boundaries](docs/atum-world.md). Signed package checks remain separate.
## Fixed dusk comparison · 22 December 2026

The [Metal study](docs/godot-dusk.md) measured a 24% smaller peak six-minute fall at one house, partly through earlier darkening. Day and night controls matched exactly. Five offline tests passed. Nine Metal fence timeouts invalidated the separate moving baseline, so the trial motion capture did not run. Keep the original lighting. Repeat package and motion checks under lower load before approval.

## Paired dusk capture checks · 22 December 2026

Use the [matched dusk procedure](docs/godot-dusk.md) on a quiet Mac. Regenerate both reports to record the lighting profile and camera direction. Five offline validation tests passed and the headless clock check passed. The retained fixed-clock walk was rejected at frame zero (18.3 instead of 18.2). The 489-frame comparison is still outstanding. No change to gameplay or default lighting.

## M3 twilight experiment · 22 December 2026

The [dusk study](docs/godot-dusk.md) traced the rapid fall to both modelled twilight and the ambient blend. Anka World 8e95533 retains the existing default. Use `--twilight-study` after the Godot argument separator to try the new response. The standalone suite, two-region CPU sweep and four headless visual_light runs passed on the staged project, testing both curves with and without Economy. The intentional legacy water fallback warning appeared in each. No new Metal or package result. Repeat the window light validation under lower load, then compare both twilight curves in motion before choosing a default.

Independent review found no blocking issue for an opt-in study. Both directions of the endpoint assertion passed across 1,338 samples. The architecture harness now supports `--advance-dusk` and passed `--verify-dusk` headless. The matched GPU comparison remains open.

## M3 window lighting validation · 22 December 2026

The [street lighting build](docs/godot-window-light.md) uses Anka World e68e5ea. Review found dim red-biased emission. The corrected sRGB conversion passed the warm Metal fixture and engine CI. [Package results](records/runs/engines/window-light/assembly.log) include 15 valid enabled views. Hold for isolated validation. Different control frames came back black on repeat, Metal reported a fence timeout and the traffic matrix ran out of time. Heavy swap activity coincided with these failures. Cause unknown. Recheck under lower load before more visual work. No laptop installation or release.

## M3 built environment · 22 December 2026

[Architecture](docs/godot-architecture-detail.md) is assembled with the weather shelter and Anka World aff3cc0. The native build derived 9,164 framed openings from 9,179 panes, with the 15 already cased pier windows excluded. Street-level detailing is visual only.

The signed Mac package passed [file and render checks](records/runs/engines/architecture-detail/check-package.log). The full native suite exited 0. Cinematic and Balanced each produced 18 verified frames across six views. [Roof trials](docs/street-shelter.md) passed on M2 Metal. The MacBook install remains on M2 lighting. Check thin frames in motion and doorway transitions on the laptop before judging street realism. The façade dimensions are inferred and the entry lamps do not cast shadows.

## Beach surface · 22 December 2026

[Beach pass](docs/godot-beach.md) integrates Anka World 7348f33 with the two beach approaches, tide deposits and pose-driven footprints. The new texture relief affects light, not collision geometry. Review the low-sun grade and motion in play.
## M3 beach approaches · 22 December 2026

[Beach step camera](docs/beach-steps.md) is staged on feat/beach-ground. The assembled signed export passed 45 captures and the cinematic study passed 18 frames. Footprint pixel controls passed for both avatars. The 24 camera paths and five adjacent focused checks passed headlessly.

## M3 near vegetation · 22 December 2026

[Vegetation pass](docs/godot-vegetation.md) uses Anka World 0abf186 after the slope culling correction. The signed export passed all 15 captures with plant and exclusion mask counts. Both study tiers passed 18 samples. The first build at a 0.5 m step on the driving pass cost 2.33 ms extra per unpresented frame. The main open issues are the transition to distant cards, cost in motion and lack of interaction with feet or tyres. No expansion.
## M3 · Malibu environment · 21 December 2026

[Lighting and landscape](docs/godot-environment-art.md) integrates Anka World 1480c48 and the [six-location study](docs/m3-environment-study.md) on top of the crossing fix. The signed Mac app passed all 15 standard captures offscreen. 48 native checks, 18 matched views, 18 balanced samples and the rendered pier stop passed. Shrubs and hills are the biggest change. Beach detail, thin walls, contact for people and moving transitions remain open. No map expansion.

## Crossing contact · 21 December 2026

[Crossing supports](docs/crossing-contact.md) now block cars and pedestrians using the original sign placement. All 45 native entries passed, including 80 assisted arrivals and the crossing replay. Regenerate native route data before the M3 package and recheck the rendered reverse and pier approach.
## Atmospheric lighting · 21 December 2026

[M2](docs/godot-photoreal-light.md) adopts the Anka World atmosphere candidate, native AgX, shared sky and water lighting and relit cloud panoramas. Keep the engine and game draft stack in dependency order. Browser appearance is historical only. 44 native checks, sampled drive and direct shadow control passed. First packaged coast frame was black. Three clean repeats and 120 transition frames passed. Cause unknown. Use verify_views.py for every capture. Historical bench contrast and ridge visibility checks remain open.

## Engine landing order · 21 December 2026

[Integration guide](docs/atum-world.md#candidate-pins-and-landing-order). Anka World is a published candidate. Land the engine before integrating the game into main. Verify ancestry after fetch and refresh the game pin after a squash or rebase. The existing signed M1 trial predates the license heading change.

## Native foundation · 21 December 2026

[Anka World](docs/atum-world.md) is the shared Godot engine. Develop reusable systems upstream and pin tested revisions in each game. Malibu is the proving ground. Target AAA photorealism against reality in motion. Preserve Three.js as historical work and an independent playable edition. Its appearance and implementation are not acceptance criteria.

## Exterior optics · 21 December 2026

[Vehicle finish](docs/godot-coachwork.md) restores the roof, rear tint, moving door optics and paint. Runtime aa1226e passed 43 native checks, seven Metal poses on both cache formats and 15 packaged views. Local reflections and the recorded pier lamp collision remain open.

## Parking geometry · 21 December 2026

[Manual arcs](docs/godot-parking-arc.md) anchor low-speed turns at the rear axle and roll tyres along separate paths. Runtime 738d32c also fixes handbrake stop creep and passed 15 exported views. Both baseline and candidate drive through the pier lamp on a tight reverse. The next step is street fixture collision from shared placement data. Compare parking feel on hardware before expanding.

## Road wheels · 21 December 2026

[Wheel rendering](docs/godot-tyres.md) follows the simulated turn, uses both rolling radii and keeps tyre shadows on the ground. Runtime 8017dbc passed 41 native entries, six wheel views, the assisted pier arrival and 15 packaged views. Independent review prompted a steering limit at assisted stops. Manual driving feel still requires owner assessment.

## Third playtest · 21 December 2026

[Grounded motion](docs/grounded-motion.md) covers the slab edge, separate leg support, depleted Shift, door movement and daylight street shading. Runtime 5ebb092 passed 40 native checks, eight crossing trials and 15 packaged views. The reviewed heel hover was corrected and the replacement app verified on the laptop. Keep the previous app for comparison. Continuous contact and final motion quality still need playtesting.

## Second playtest follow-up · 21 December 2026

[Player contact](docs/player-contact.md) covers personal space, short stopping distance, kerb camera smoothing, assisted roadside guardrail and parked-car jumps, and precise lighting control. The signed build and film are in `~/Wanderlust-native/Contact-171b3ca`. O opens the clock and rain panel. The separate 171b3ca app and its game data were verified on the MacBook Air. Fable identified pier gridlock on extended play. The correction passed 30 minutes at both 30 and 60 Hz, with eight walkers making 11 to 13 turns each. Ask the owner for a hands-on retest. Keep the 90-minute sweep focused on the current slice. Further work includes authored vault poses, traffic-aware landing rechecks, wheel contact, visual depth and eliminating stalls.

## MacBook playtest follow-up · 21 December 2026

[Motion and contact changes](docs/godot-motion-feel.md#integrated-playtest--c6889d3) and the [reality-source adapter](docs/reality-sources.md) are assembled at c6889d3. All 36 native checks passed on the new export. The reviewed parallel-kerb fix is included. Camera, ground and timing changes need hands-on feedback. Keep the 90-minute sweep focused on the existing slice. Prioritize tyre contact against the actual drawn surfaces, full-speed stride timing, low obstacles, frame stalls and material realism. The next evaluation is a playtest, not a scale-out decision. Keep personal screenshots out of the repository.

## Motion, ground contact and street light · 21 December 2026 · local candidate

Branch `fix/golden-slice-playtest`, not pushed, no package yet. A MacBook Air M2 playtest of Studio-627598e reported 2000s driving feel, sunk feet, limping, broken running and jumping and an orange pool on the road near station 16872. [All four causes were reproduced on Metal and fixed](docs/godot-motion-feel.md): lamp washes drawn opaque by day, one sidewalk height against a slab drawn at three, a 60 Hz step drawn at display rate, and instant walking, turning and jumping. The car body now pitches and rolls, the chase camera trails, and a kerb touch scrapes instead of stopping. The build bakes a footing grid from the section meshes. The native suite passed in full with four new checks. Browser edition and version 1 saves unchanged.

The review also caught a parallel kerb impact that could make speed and suspension non-finite. The corrected calculation passes the headless locomotion regression.

Open: the car still ignores drawn ground height on the sidewalk and the pier lot, low drawn objects have no collision, one 110 to 147 ms frame follows every launch, and asphalt is about 2.4 times darker than a midday reference photograph. No matched browser capture or video was reviewed in this pass. Next step: four wheel samples from the footing grid into `chassis.gd`.

## A Day in Malibu · Carbon Beach Studio · 21 December

[Home preview 627598e](docs/beachfront-home.md) lives in `~/Wanderlust-native/Studio-627598e`. Use 6 for a fresh morning or park at The dune trail and walk in. The furnished apartment uses real connected terrain, a working bathroom mirror, automatic entry, switches and two usable seats. Kitchen, shower, WC and sleep actions update state immediately. The native suite and cross-process home saves passed. Opus cleared the runtime. There was a Metal timeout on the wet drive. Prioritize continuous frame pacing, smoother entry and physical routines. Continue the active 90-minute sweep against the [golden slice brief](docs/golden-slice.md), preserving the working browser edition.

## Active direction · 21 December 2026 · Human Presence

The owner resumed the 90-minute T3 sweep at 11:06 ICT. This supersedes the earlier pause notes. Follow [the golden slice brief](docs/golden-slice.md) until Malibu is ready for owner evaluation. Prove reusable foundation changes in real play. Preserve the browser edition and separate saves. No automatic expansion, merge or public deployment.

[Human Presence](docs/human-presence.md) at 27ab494 removes frozen portrait fragments, adds near-field expressions and reuses the existing actor assets. The Mac package, comparison gallery and fixed-step film are in `~/Wanderlust-native/Presence-27ab494`. Rebuild old scenery caches. The 31 native checks passed. Opus approved the runtime. The follow-up narrows the scenery filter. See the [off-axis gaze limits](docs/human-presence.md#independent-review--21-december). Continue with human motion, framing and performance in ordinary gameplay. The remaining notes below are historical.

## California Light · 21 December 2026

[Preview 9ed699d](docs/california-light.md) adds marine mist, cloud movement and a shared solar response on water, sky and shore. L now includes dawn, sunset and blue hour. Shift+L retains the cabin lean. All 30 native checks, 15 packaged captures and both shoreline motion checks passed. Opus found no blocking issues. The 18-second film, matched gallery and app are in `~/Wanderlust-native/CaliforniaLight-9ed699d`. The wet drive reached the pier with six pauses over 100 ms. No automatic sweep or public deployment.

## Living Coast · 21 December 2026

[Native preview e1b9f45](docs/living-coast.md) adds wind, rain on rock, less uniform sand and temporary sandal marks. Both beach approaches passed from the car. All 30 native checks passed. The signed Mac build and 16-second film are in `~/Wanderlust-native/LivingCoast-e1b9f45`. Opus reviewed 5cfc606 before the sandal and distance reset refinements. The latest wet drive reached the pier with two gaps over 100 ms. Continue profiling before claiming smooth performance. The automatic sweep stays paused.

## Coastal architecture · 21 December 2026

[Native preview bc8a80e](docs/native-architecture.md) adds continuous views through grouped window panes, curtains, glazing and stucco. Reused existing panoramas, scans and layouts. The [import change](docs/native-import-memory.md) cuts temporary allocations. The native suite and packaged captures passed. A 532 ms wet-drive stall remains. Local build in `~/Wanderlust-native/Architecture-bc8a80e`. Opus approved d739d38 with no blocking findings. The follow-up adds build-time glazing validation and a three-box regression. Keep the sweep paused and the existing editions intact.

The ca4a8c9 Mac comparison is in `~/Wanderlust-native/Light-ca4a8c9`. Both pier drives arrived but intermittent stalls and one Metal timeout remain unresolved. See [evidence](docs/native-light.md).

## Native coastal lighting · 20 December

Godot is the chosen foundation. The first material and light pass runs on the existing 2.9 km slice. See [art direction](docs/native-light.md). The California browser game remains separate.

- **Current playable milestone — Malibu One in progress**
- **Baseline tag — `bush-street-01`**
- **Historical files — [archive/bush-street-01](https://github.com/minhnkn22/wanderlust/tree/archive/bush-street-01)**
- **Home — [minhnkn22/wanderlust](https://github.com/minhnkn22/wanderlust) · public during development**

## Native Malibu One trial

The [driver glass fit](docs/godot-glass-clearance.md) passed isolated geometry and travel checks. Rendered coverage and the new camera path remain to be verified together.

The latest local Mac package is [02d517f](docs/godot-cabin-rain.md#assembled-cabin-rain--02d517f). All six additional panes use the same rain optics. Accumulated wind travel reduces jumps during speed changes. B-pillar coverage, driver clipping and transparent scenery remain incomplete.

The previous Mac package is c38abf1 with [wet glass](docs/godot-rain-glass.md#combined-package--c38abf1) and [exterior wipers](docs/godot-exterior-wipers.md). The wet drive passed with one 435 ms gap. Transparent scenery, other panes and sustained performance remain open.

The preceding Mac package is [15ac1fa](docs/godot-ridge-visibility.md#combined-mac-comparison--15ac1fa). All tagged road and vehicle samples survived the 52 turn poses. Distant wall occlusion and intermittent frame stalls remain open.

The preceding Mac comparison is [1306c08](docs/godot-coastal-depth.md#combined-coastal-package--1306c08) with surveyed ridges, dusk haze and [rock detail](docs/godot-coastal-rock.md). Two pauses above 100 ms occurred on the real-time drive. Far-object visibility and rock shadow detail remain open.

[Character entry tests](docs/godot-crew-activation.md) now cover walking and waiting for all 12 residents. The early binding experiment left the long pauses unresolved and is excluded from the runtime.

[One heavily traced wet drive](docs/godot-crew-activation.md#one-traced-wet-drive) linked Nico and Lou's slow entries to swap faults on the thread updating them. Two Metal fence timeouts limit the comparison with normal play.

The preceding package is [8fe2a3a](docs/godot-driver-light.md#combined-mac-package--8fe2a3a) with night hand lighting and [mirror shadow recovery](docs/godot-mirror-night.md#assembled-metal-checks). Left mirror brightness, skin tint and frame pacing still need work.

The previous package is [b42c824](docs/godot-interior-light.md#combined-package--b42c824). The visor and door trim are closer to the browser and [partly visible mirrors](docs/godot-mirror-glass.md#combined-metal-checks) refresh while turning. The [previous visual pass](docs/godot-visual-parity.md#packaged-results) remains available. The daylight pillar remains darker than the reference.

The previous local Mac build is 6f45de0 with [offline music controls](docs/godot-music-controls.md) and [both original tracks](docs/godot-music-audio.md). Audio hardware, browser listening parity and intermittent rendering stalls remain open.

The preceding local comparison was 9e52bd1. [Mirror tilt](docs/godot-mirror-dip.md) and [low-light reversing](docs/godot-parking-motion.md) passed combined Metal checks. I toggles tilt independently of trip saves. The pier gained contrast while the lit apron lost some. Occasional first-use stalls and partial mirror visibility remain open.

[Matched drive timings](docs/godot-wipers.md#matched-pause-probe) show intermittent stalls in dry and wet conditions. The original 667 ms pause remains unattributed.

[Two instrumented wet drives](docs/godot-wipers.md#wet-update-timing) both paused near 15,740 m mostly outside the game callbacks. Separate long frames spent 190 ms in people and 183 ms in scenery streaming. A third drive crossed that stretch in 184 frames with a maximum gap of 12.921 ms. All six gaps over 100 ms fell outside the thread sample. The underlying waits remain open.

[Windshield rain](docs/godot-wipers.md) is in the separate fbb6987 Mac build. The driver can switch between automatic, off, intermittent and continuous sweeps. The native save remembers this choice and older saves default to Auto. No browser profile changes. Visual parity is still open, including refraction, exterior motion, contact and cockpit features.

[Driver window](docs/godot-window.md) is in the separate Mac package at 718e0bf. J controls the glass and cabin audio, K rests the arm and Shift+L leans outside. L cycles time. Previous builds and the browser edition are unchanged.

[Boarding](docs/godot-boarding.md) is in the separate native Mac build at eba33f5. Both drivers passed the shop and pier checks with regenerated clips. Earlier saves parked in tight spaces retain immediate entry if the handle is reachable. Saving during an animation resumes at the destination. On branch t3/car-boarding-motion the motion is rebuilt on captured clips, with its own way in and way out. That version passes the native suite and is not packaged yet.

The [second Mac comparison](records/runs/engines/native-parity/README.md) includes the [café handover](docs/godot-counter.md) and [passing and exit planning](docs/godot-traffic.md) with separate traffic regression vectors. Headless tests, Metal lamps and the [mapped wash comparison](docs/godot-shore.md) passed. The new app was tested separately on M2 and leaves the first package available.

[Godot 4.7.2 Forward+](godot/README.md) runs the 2.9 km station and pier corridor locally with its own controls, people, sound and saves. The browser version is still authoritative. [Fifteen views from the signed local Mac comparison](records/runs/engines/malibu/README.md) show the cockpit, road, rain, station and water. Visual and gameplay parity have not been established.

## Optional engine comparison

[Engine Lab](lab/engines/README.md) compares the Golden Gate Hotel block in Three.js r187, Godot Web and native Godot 4.7.2 Forward+. Use `NATIVE_OUT=../field MAC_EXPORT=1 npm run build:compare` after the production build and open `/compare/?engine=three&lab=1`. The native M key and browser M2 sweep replay matched scenes and export locally comparable reports. The native controller is experimental. Keep the main game in Three.js pending Mac measurements and a larger streaming and gameplay trial. [Run evidence](records/runs/engines/field/).

## Start here

A session ended on 18 December 2026 with people mid-transition to ready-made avatars. Read [HANDOFF.md](HANDOFF.md) for where it stopped and what comes next.

Read [the vision](VISION.md), [engineering rules](AGENTS.md), [engine decision](ARCHITECTURE.md) and [world-building guide](WORLD_BUILDER.md). The [development log](DEVELOPMENT_LOG.md) links to evidence. [Backup and recovery](BACKUP.md) explains what to save and how to restore it.

Wanderlust is a free-roaming California road trip. The player chooses when to drive, get out, sit, eat, sleep or turn back. The northbound destination gives the trip direction. The coast and the ordinary moments along the way are the main experience. Keep the game enjoyable on everyday laptops. Stay with free, licensed assets and browser-native Three.js first. Keep measured world data and simulation portable for later renderer experiments.

## Local candidate · 19 December 2026

[Roadside stations](docs/malibu-roadside.md) have a painted pull-through bay, worn concrete, asphalt transitions, approach signs and lit entrances. Moonbucks and Tide Basket passed opposite-direction visits. The five-launch coffee trip and inline streaming passed. Day, evening and night comparisons added 2–3 calls and kept the peak at 16 samplers. Review, full regression, production build and release remain with integration.

## Live on the private game link · 19 December 2026

[Terrain and planting](docs/malibu-terrain.md) and the changes below shipped in b14eef8. Browser streaming, full regression, production build and both online and standalone driving passed on the Mac mini. These results cover the Malibu segment. The last full 461-mile run predates this release.

[Overnight assistance](docs/malibu-overnight.md) anticipates a stay before the last shop. Representative two-way service and payment regressions pass locally.

[Directional shore sound](docs/malibu-spatial-sound.md) uses the signed tide field on the Malibu deck. The mixer tests pass. The browser foam channels reversed on the opposite bench and the offline master muted and resumed.

The [long exit queue check](docs/malibu-traffic.md) now passes locally. Review also corrected a recovery request as the queue pulled away. Fourteen queue releases passed with the real cruise controller.

## What runs

**Malibu real-time play · 19 December · Live.** [Frame measurements](docs/malibu-performance.md) reproduced the stall at 16,704 m. The road and building streams now prepare one neighbour each before activation. The ordinary M2 replay saw a 131.8 ms maximum and 25.7 ms p95, compared with 534.5 and 25.0 ms before. Two gaps exceeded 100 ms. A repeat peaked at 154.6 ms with five gaps over 100 ms. Opus cleared the change, npm test and production build passed and both live and standalone driving passed.

**Malibu One · 19 December.** [Road replay and timing](docs/malibu-traffic.md) reached Fort Point with no recoveries and positive needs throughout. A real-time Moonbucks to pier run completed with 12 stalls over 100 ms on M2. [Counter and camera](docs/malibu-contact.md) passed in the assembled game. Opus cleared the assembled 3abb9b6 after reconnection. Full npm test, the five-launch restart, the beach walk, five shore views, production build and both live drivers plus offline acceleration passed on the Mac mini. Published to the private game link.

**Malibu shore · 19 December.** [Wet sand, foam and reflection study](docs/malibu-shore.md) on the existing tide field. The integrated beach walk passed after measuring the waterline crossing and waiting for the door. Terrain now uses 16 samplers at peak. Live with the road changes.

- **Opening.** Character creation, Dewey Street, Bubuey's patio breakfast, Santa Monica and the highway. The default white Model Y has the FRANK plate. The character has a separate name.
- **The drive.** Highway 1 toward Fort Point with regional scenery, optional excursions, traffic, manual handling presets and Autopilot. The guide, travel album and checkpoints invite detours. See [roadbook](lab/roadbook.md), [Central Coast](lab/central.md), [vehicle dynamics and King City](lab/roadDynamics.md).
- **On foot.** Hotel and shop visits, meals, rest, activities, customization, personal needs and local profiles. Player progress lives in browser storage. No player's save, login or account credentials belong in this repository.
- **Malibu continuity · 19 December 2026.** A stable manual save also refreshes normal resume before the browser closes. The manual slot stays separate as the journey continues. The [restart check](lab/malibuTrip.mjs) follows one paid coffee from Moonbucks to Malibu Pier and back to the Model Y. [Local evidence](records/runs/malibu/continuity.log) covers a temporary Chromium profile and fixed simulation frames. Other browsers, offline files, visual contact and interrupted actions remain unverified.
- **Getting in and out.** The Model Y driver follows the seat through suspension movement and tilts with the car until standing. `npm run lab:get-out` checks both default characters against the roof on the highway, sloped sand and a district street. Other body shapes have not been measured.
- **People.** The player, pedestrians and staff share one CC0 body with measured adult proportions and a seamless neck. Heads blink and emote with measured expression shapes, with textured eyes and painted brows. Passers-by wear fitted CC0 MakeHuman tops, trousers, shorts, a skirt and shoes in eight outfits, with eleven hair styles; everyone has modelled shoes. Standing people shift weight and breathe on individual clocks; this is procedural, not captured. Skin, teeth, the T-shirt, player hair, one shared body shape and stiff resting arms are still weak. The earlier body remains behind `?body=legacy`. [Before and after, limits](lab/people.md).
- **People, in transition.** Passers-by now use ready-made Microsoft Rocketbox avatars (MIT) on captured walk and idle clips; the player does too, as a chosen character (defaults: a fair-skinned Female_Adult_03 in tank top and jeans, and Male_Adult_07 in blue blazer, white shirt and beige trousers), with the generated figure kept as the Custom choice. Apron staff wear avatars with a painted apron; other staff and the companion still use the generated figure. The first-person driver is the chosen avatar, seated with its own arms solved onto the wheel and what it holds; the hand-built cabin body remains for the Custom figure, while an avatar loads and offline. Whatever a person holds (drinks, food, packets, a cigarette, the car door, handlebars, a rod) is solved on the avatar's own arm from one description of its shape. The plan is to move every person to avatars and clips, keeping the old pose system only for bespoke actions. [Trial, pairs and gaps](lab/people.md).
- **Hand contacts · 19 December 2026.** The burger tips down at the lips. Both default players wrap their thumbs over packets and lunch boxes. The Pismo board, dog lead and fishing station and both players' casts now follow the equipment. The Gardens paddle passed a full stroke. [Fixed views, measurements and limits](lab/people.md#19-december-2026--food-and-shore-gear-after-pr-4).
- **Region pass.** Inland slopes carry a shared understory layer of low scrub on every region. Generic buildings take scanned brick and clay tile through façade family data, with a flat fallback on Light graphics. Santa Monica street trees are 70% baked Jacarandas (trunk, boughs and leaf cards from a CC0 model through `art/trees/bake.mjs`), placed by data; better in form, softer in leaf up close, and 8–14% more draw calls in the measured views. [Audit, pairs and next steps](lab/region.md).
- **Newest block.** At 775 Bush Street, feet and tires use the rendered district pavement. The hotel lobby stays level. The player can step up from the street and Autopilot can parallel park, check in and leave. [Evidence and limits](lab/bushStreet.md).
- **City build-out.** Both cities already drive and walk end to end on generated streets and buildings from the map extract; the detailed street layer was thin. Bush Street now carries the hotel's kerb, parking lane, trees and fronts on both sides from Powell to Taylor (eleven data-only `streetRuns`, 454 m). Santa Monica gained signalled crossings at Walgrove × Rose and 23rd × Ocean Park and traffic on Walgrove and Rose (`/?avenue=rose`, `/?avenue=ocean-park`). Fronts, colours, trees and the two signals are invented or assumed; nothing was compared with a photograph. [Audit, evidence and limits](lab/cityBuildout.md).

## Run and check

The [assisted California check](lab/north.md#one-continuous-california-morning--19-december-2026) completed a fresh Dewey start, paid breakfast, 12 service stops and Fort Point in one accelerated session with traffic and collisions. [Full record](records/runs/california/fort-point.jsonl). The driver arrived with hydration and restroom comfort depleted. Sampled rendering leaves real-time performance open.

Use Node 24 with npm. Run `npm ci`, then `npm run dev`. Use the development URL printed by Vite. Append `?district=sf&stop=golden-gate` for the hotel or `?mile=116.34&view=driver` for the highway. Press **G** for assistance and **T** to explore.

Run `npm run test:handling`, `node lab/opening.mjs` and `npm run build`. The full regression command is `npm test`. Browser checks require Chromium, installed via `npx playwright install chromium` if absent. The static build is in `dist/`. The standalone game is `dist/Wanderlust.html`.

The player checks cover drink contact after switching avatars and picking up a packet while carrying a cup (`npm run lab:first-look`), the seated motion sample used in play (`npm run lab:hands`) and an avatar arriving while the driver eats (`npm run lab:cabin-hands`). `npm run lab:gear-hands` checks palms against rendered equipment in three settings. `npm run lab:get-out` follows the player out of the car and back in. The hill check (`npm run lab:hill`) includes long frames that cross the suspension reset distance.

Run `dev-server run --name wanderlust-malibu -- npm run lab:malibu-trip` for the separate restart regression. The script owns its loopback Vite server and launches one Chromium process at a time with the same disposable profile. See [the development log](DEVELOPMENT_LOG.md#19-december-2026--morning-coffee-across-browser-restarts) for the playable route.

The separate `npm run lab:pier` check verifies getting up after restoring a seat before testing boarding at the door. The restart regression covers the actual walk back.

[First-person shoulder checks and counter pickup](docs/malibu-contact.md) now pass in the integrated cabin lab. The Malibu One work in progress covers [needs and stops](docs/malibu-needs.md) and [traffic at merges and queues](docs/malibu-traffic.md). The original 461-mile result remains the baseline.

## Where to continue

0. Continue the [reference region pass](lab/region.md) with draw calls, beach detail, plant cards and a moving review of roadside lighting in rain.
0. Continue the people upgrade from [the people note](lab/people.md): skin detail and teeth (a converted CC0 set waits unwired in `src/assets/wear/`), body shapes so garments fit men and women, a better T-shirt, the new hair in the creator, level of detail for dressed passers-by and a frame rate on real hardware, captured idles and a fixed pose set at noon and night. Remove the legacy body when comparisons are done.
1. Continue the [city build-out](lab/cityBuildout.md). First measure Bush Street on a real integrated GPU: the new blocks add 34–79% presented triangles in fixed views, and the frontage kit has no reduced far mesh. Then compare the Bush Street fronts, block ends and crests to references (not possible in the session that built them), teach the kit streets that run along X so Powell, Mason and Taylor can be built, fill the rear of kit lots, and verify the two assumed Santa Monica signals. Test manual and assisted departures down the extended block.
2. Revisit the complete Santa Monica departure and San Francisco arrival with matched dawn, noon, dusk and night views. Check both cockpit and on-foot cameras. Record cost on a representative integrated GPU.
3. Use the [route comparisons](lab/benchmarks/README.md) to prioritize uncovered or weak miles, then apply the proven recipes to other places. Keep the California drive first. Tokyo, Seoul and the Gold Coast remain future destinations.

**Fidelity limits.** Geographic coverage and polish vary. The 4.7% Bush Street grade is an estimate. Other Bush Street grades are fitted to a 32 m elevation grid. The Bush Street fronts beyond the hotel are invented on measured footprints. Neighbors, interiors and car geometry include artistic reconstructions. The current game is a playable prototype. A full street-by-street survey, production photorealism, universal driving reliability and representative hardware performance remain open.

## Maintenance

Update this page and the development log in the same commit as each milestone. Run `npm run backup:github` after review and commit. Keep the current facts here, the history in the log and the implementation evidence in the lab. Record what was actually tested and what remains unknown.
