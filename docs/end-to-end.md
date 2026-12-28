# Wanderlust end to end: architecture and build plan

> [release-one.md](release-one.md) goes before this where the two differ (29 December 2026).

Written 27 December 2026 as a plan. No product code was changed. Reviewed once against the local game and engine sources. No builds or network requests in review.

**Marks.** (M) measured: read in a named file, or returned by a request made today. (I) inferred from what was read. (G) guessed: a number to be replaced by a measurement in the slice that names it. Nothing was built, run in Godot or opened in a browser for this plan.

## 1. The plan in short

1. **One game.** The whole trip is one Godot project, `places/california/`, which is today's `places/bixby/` under a new name. It already stands on Atum World's long road (`onward`), its car (`streets/ride.gd`) and its saves (`interface/keep.gd`). `godot/malibu/` stays buildable and playable as it is until its content has moved, and is then retired from the page. The Three.js game supplies the story. Slice 10 lists the remaining Malibu geometry from its bake.
2. **One road coordinate.** A place is *a stretch id and metres inside that stretch*, as Bixby's saves already have it. Use the same frame in town. Prove the joins on the through route before adding city side streets.
3. **Three tiers of one stretch, same line, same cut, same id.** *Sketch* (map and 10 m height sources, in batches), *survey* (the engine's automatic pipeline, with local corrections as in Big Sur), *dressed* (looked at, with what tools cannot know). A better tier replaces a worse one without a save or the story noticing.
4. **Two packs of every stretch.** A light one for the browser (target 6 MB, 120 MB in memory) and the full one for the app (50 MB mean unpacked for the stored portion).
5. **The story is the old one,** kept in data: wake at 2392 Dewey Street at 8:06, breakfast at Bubuey's, the Incline, Highway 1, ten highway stops and San Francisco, Fort Point, and then one more: check in at 775 Bush Street. The old guidance ended at Fort Point.
6. **The real distance stays.** Nothing is cut out of the road. Somebody finishes by saving and coming back, by letting the car drive, and by *riding ahead*: the same trip advanced to the next stop without being drawn.
7. **First slice:** play the story in a small browser prototype with explicit cuts. Two days is a time box (G). The continuous drive comes later. Then four lanes side by side: game, browser, road factory, and the places that want a strong visual hand.
8. **The interface is a slice of its own and is already in work.** Much of what makes the old game look better at the story's places is on the glass, not behind it: the logo, a status bar with five gauges, a live map, a guide card with a photograph, key hints, a studio before the trip (5.6). The coordinating thread is building status bar, map and card as Godot controls in Atum World. This plan says what each stage must hand them, and puts the studio and the guide's stories in as slices 15 and 16.

## 2. What was claimed, and what the repository says

| Claim in the brief | Found |
| --- | --- |
| Malibu and Bixby are two Godot projects with different game layers | **True.** (M) Malibu: 2,900 m, route metre 15,100 to 18,000 of the *old game's* line, relative to origin (-15000, 0, -3000) (`godot/route.mjs:30-33`, `godot/README.md:3`). Its scenery is baked out of the Three.js game through Chromium (`godot/README.md`, "Shared data and limits"). Own road (`godot/malibu/road.gd`, 505 lines), own traffic (`flow.gd`), own car (`motor.gd`), game layer of 1,784 lines (`game.gd`). Bixby: 380 lines (`places/bixby/game/main.gd`) on the engine's `onward/road.gd`, `streets/ride.gd`, `walking/walker.gd`, `interface/keep.gd` (`main.gd:6-20`). It has no needs, money, café or home |
| All 740 km at a stretch's quality is weeks of machine time and 40+ GB | **Unknown.** (M) Big Sur has 15 stretches for about 75 km (`places/bixby/STATE.md:3`). The engine estimates five minutes and 32 MB each (`tools/landscape/README.md:50`). The 12 stretch packs in `places/bixby/store.json` average 45.4 MB packed (`bytes`) and 50.0 MB unpacked (`size`, range 30 to 89). They exclude houses and swell. (I) At 5 km each, 155 stretches including cities would mean about 140 new ones, 7.8 GB unpacked for that portion and 13 hours for 155 at the quoted rate. This excludes retries, temporary files, new engine work and inspection. (M) `df -h /` showed 8.0 GiB free at planning and 6.4 GiB at review. Measure peak scratch space before each batch |
| A browser tab cannot hold much | **True, and not yet measured for a stretch.** (M) Malibu in Chrome on the M2 MacBook: pages 2.8 GB, graphics process 1.6 GB (`docs/godot-browser.md:27`). (M) Ground pictures of a stretch lie uncompressed in video memory, about 90 MB each (`onward/README.md:59`). (M) `onward/road.gd` reads the next stretch on another thread (`onward/README.md:5`); the page is exported without threads (`docs/godot-browser.md:45`, `web_nothreads_release.zip`). (M) `places/bixby/game/export_presets.cfg` has no web preset. No measured tab run of a stretch was found. Test it in slice 4a |
| The real drive takes 8 hours | **Close for the old simulation.** (M) One accelerated assisted run took 27,026 simulated seconds, 7.5 hours, for 741.8 km with 12 service visits and 3 charges (`lab/north.md:11-13`). Section 3.4 says how the old game dealt with it |

## 3. The story

### 3.1 What the old game did

(M) The trip is specified in `src/builder/pacific.json`, the two district packs and the game logic cited below.

- **Start.** "start in the guest room at 2392 Dewey Street in Santa Monica at 8:06 am. The white Model Y is outside. The first pin is Bubuey's at 1814 Berkeley Street" (`README.md:79`). `"origin": "sm/dewey"`, `"departure": 8.1` (`pacific.json:4-5`). A new trip has $50 (`README.md:190`), food 78, water 68, energy 95, comfort 90, battery 78 (`src/journey.js:12-17`). `godot/malibu/game.gd:103-109` has the same numbers.
- **Opening.** Three title cards over the live scene, with "Skip intro" (`src/opening.js:21-38`).
- **Breakfast.** `firstStop`: venue `sm/bubueys`, seat on the patio, order `chagaccino` and `brekkie`, tip 15 (`pacific.json:74-82`). G walks to the car, drives, parks in the marked guest bay, finds a table, orders, eats some, packs the rest and heads for Highway 1 (`README.md:101`). "The first completed purchase at the breakfast stop counts at the counter or at a table" (`README.md:107`).
- **Sixteen checkpoints** (`pacific.json:84-153`): `dewey` (rule `home`), `berkeley` (rule `order`), `incline` (radius 100), `pch` (station 180, radius 165), `cross-creek`, `santa-barbara`, `pismo`, `piedras-blancas`, `ragged-point`, `gorda`, `julia-pfeiffer`, `bixby`, `point-lobos`, `santa-cruz`, `san-francisco`, `fort-point`. "Stops have independent earned flags. The world does not assume that the player moved consecutively through the list" (`ARCHITECTURE.md:80`).
- **Finish.** `"finish": "Golden Gate Bridge · Fort Point"` (`pacific.json:6`). Within 45 m of the marker (`src/play.js:1489`) `arriveFinish` shows the view, clears the pin, records name, hour and miles, and says "Golden Gate Bridge · Fort Point · N mi travelled · 7 to photograph the bay" (`src/play.js:1447-1463`). "Fort Point ends the guidance and leaves you in free roam … The bridge is scenery" (`README.md:115`). "The bridge is a viewing destination, with no crossing into Marin" (`lab/north.md:46`).
- **The hotel was not the finish.** The Golden Gate Hotel at 775 Bush Street is a lot one can enter, check into and sleep in (`src/builder/districts/sf.json:261-297`, `README.md:123`). The `hotel` field in `pacific.json:83` names `sm/mariner`. Set the new destination explicitly to `sf/golden-gate`.
- **The way into San Francisco was fitted, not real.** The highway ended at a gateway beside Fisherman's Wharf (`sf.json:379-390` and its top-level `station`), and the stage text sends one "west via the Marina and Crissy Field" (`pacific.json:66`). "The connectors are fitted to the game highway endpoints" (`DATA.md:53`). (I) Use 19th Avenue and Park Presidio for the real approach. Verify the turns against the current extract.

### 3.2 The stages of the new game

One file, `places/california/game/data/journey.json`, holds this table. Triggers name a venue id or a geographic point with a radius, never a route metre or a place in a list.

| # | Stage | Place | Begins when | Earned when (checkpoint id, rule) |
| --- | --- | --- | --- | --- |
| 0 | New trip | — | New trip chosen or no save exists | — |
| 1 | Wake | Guest room, 2392 Dewey St, stretch `sm_dewey` | Trip begins: 8:06, standing by the bed, car parked outside | `dewey`, `home`: at once |
| 2 | To breakfast | The streets to 1814 Berkeley St | The player leaves the room, or presses G | — |
| 3 | Breakfast | Bubuey's and its alley | Manual bay offer within 24 m, below 3.7 m/s and with a parking path (`src/play.js:2621-2632`), or on foot at the door | `berkeley`, `order`: a ticket is paid at this venue |
| 4 | To the coast | Ocean Avenue, California Incline | `berkeley` earned and the player is back in the car | `incline`, within 100 m; `pch`, within 165 m of a point 180 m along the highway |
| 5 | Highway 1 | 10 named stops, Cross Creek to Santa Cruz | `pch` earned | each by `near` on the right road. (M) Old defaults were 180 m along the route and 65 m for local points, with district and journal exceptions (`src/profiles.js:71-83`) |
| 6 | San Francisco | 19th Avenue, Park Presidio | Entering the first city stretch | `san-francisco`, on entering |
| 7 | The Golden Gate | Fort Point, Marine Drive | — | `fort-point`, within 45 m for arrival. The old stamp could come earlier than the finish card |
| 8 | Check in | Golden Gate Hotel, 775 Bush St, stretch `sf_bush` | `fort-point` earned sets the pin; the desk works at any time | `bush`, `checkin`: a room is taken at this venue. **New** |
| 9 | After | — | The end card is closed | Free roam. "Nothing ends here" |

**Texts to keep,** word for word:

| Where | Text | Source |
| --- | --- | --- |
| Card 1 | "{area} / {region}" · "Wanderlust" · "{miles} miles north to the {goal}" | `src/opening.js:24-28` |
| Card 2 | "HIGHWAY 1 / NORTHBOUND" · "The open road" · "Your car is waiting outside. Stop anywhere along the coast." | `src/opening.js:30-33` |
| Card 3 | "{address}" · "Morning, {name}" · "First stop is {meal} for breakfast." | `src/opening.js:35-38` |
| Room | "Your room is ready. Set an alarm or rest for a while. The car is outside on Dewey Street." | `src/builder/districts/sm.json:257` |
| Café | "Morning! Grab a table or take breakfast to go." | `sm.json:295` |
| Roadbook, 13 stages | Name, title and tip of each, from "Bubuey's · Breakfast on Berkeley Street · Start with a Chagaccino and a Little Gordo Sandwich before heading out to Ocean Avenue." to "Find the bridge beside Marine Drive. Nothing ends here. Stay, explore or turn south." | `src/builder/pacific.json:8-72` |
| Locals | Nine people with hours, seats and lines, such as Kit: "I do a few laps before coffee. See you at Bubuey’s?" | `sm.json`, `locals` |
| Fort Point | "{name} · {miles} mi travelled · 7 to photograph the bay" | `src/play.js:1455-1461` |
| Hotel | "Welcome to 775 Bush Street. Breakfast is included with a morning stay. When would you like to wake up?" | `sf.json:297` |

Keep the thirteen old headings and tips apart from stage 12, "Fisherman’s Wharf · Explore the waterfront, then head west via the Marina and Crissy Field" (`pacific.json:63-67`), which describes the fitted way in. Proposed, invented here: "San Francisco · Through the park · Follow Park Presidio under the trees. The bridge is at the end of it." The Wharf stays a place one can go to later. Give the hotel its own final pin and desk text after stage 13.

### 3.3 What carries over between stages

One trip, never reset by a stage: the car (which, where, battery, what lies in it), needs (food, water, comfort, energy, caffeine), money, the clock and weather, the order and what is left of it, the bag, mileage, the stamps and the photographs. (M) `godot/malibu/game.gd:255-266` keeps the clock, rain, wipers, needs, battery, cash, mileage, supplies and café state across jumps. Car pose, stamps and photographs are outside `KEPT`. A stage only sets the pin and may show a text.

### 3.4 Finished, and how somebody gets there

**Recommendation: the trip is finished when the player has checked in at 775 Bush Street.** Fort Point stays the sixteenth stamp and the place where the bridge is looked at, as in the old game. The check-in is the seventeenth. The owner's words name the hotel as the end of the road, and a room at the end closes the day that began in a room. The end card shows miles, days, stamps out of 17 and photographs. After it one sleeps, wakes with breakfast included (`README.md:123`) and goes where one likes.

**How the old game let somebody finish** (M):
- The road was real length: 727,158 m (`src/data/coastal.json`, `length`). Mileage and battery use actual distance. The usual clock and needs rates are 20 game seconds per second standing and in town, 4 at speed (`src/journey.js:51-57`, `src/roadBreak.js:27-29`, `src/play.js:6826-6829`, `README.md:125`).
- G drove all of it, with automatic stops for charge, food and rest (`README.md:121`, `lab/north.md:13`).
- Autosave every 12 simulated seconds; opening the page again resumed with the car stopped (`ARCHITECTURE.md:82`, `README.md:99`).
- "**T → Checkpoints** shows all 16 stops. Use **Start here** to return to a cleared stop with your current car and supplies" (`README.md:99`, `src/ledger.js:79`). Only cleared stops.
- Travel had "Fast travel" to a pin (`src/tripUI.js:196`), and the mile slider with "Drive from here" (`src/mileMenu.js:31`, `README.md:81`). Both set the car down elsewhere at once: a cut, by the player's choice.
- Road pay of $6 per 10 miles kept the wallet alive (`src/play.js:6830`).

**What the same story needs here:**

| Need | How | Status in Godot |
| --- | --- | --- |
| Stop and come back | Save every 5 s on the page and resume in the saved stretch | Bixby uses the 12 s default (`places/bixby/game/addons/anka_world/interface/keep.gd:17`). Malibu sets 5 s on web and 12 s elsewhere (`game.gd:210`) |
| Let the car drive | G along the whole chain, with stops when battery or a need is low | Driving there (`streets/driver.gd`, `road.onward()`); stops missing |
| **Ride ahead** | With G on, on the highway: "Ride ahead to Pismo Beach · 1 h 10 min of road". Behind a curtain with the map, the same trip is advanced by that distance at the car's own pace: odometer, battery, clock, needs, pay, a service stop if one is due. It ends parked at the next checkpoint or service, never past one. Time depends on the destination download | Missing. Replaces the old Fast travel on this route |
| Start here | At any earned checkpoint, with the present car and supplies | Missing |
| The clock | The old rates, unchanged, until a whole run says otherwise | Bixby slows near dusk, independent of road speed (`lighting/clock.gd:14-20`). Malibu advances its clock with a dusk adjustment (`game.gd:754`) |

Riding ahead is not a cut: every metre can be driven, the car has travelled it, and what it cost is paid. The shortest honest first trip is then about an hour and a half (G: breakfast 15 minutes, Santa Monica to Malibu by hand 15, ten hops with a look at each, the last 20 km and the city by hand). Allow about 7.5 hours (I) at the old assisted pace. Time the new run separately.

## 4. The old game against the Godot games

(M) Malibu pins Atum World at `1bc5beff` (`godot/atum-world.lock.json:4`). The road pins `da9b3ff7` (`places/bixby/atum.lock.json:4`). It lacks `later.gd`, `Keep.all`, `foreign` and the web display tools. Engine references below use the Malibu pin unless noted. Upgrade and test the road against a common pin before relying on those features. "Malibu" is `godot/malibu/`. "Road" is `places/bixby/`.

| On this path the old game had | Old game | Godot today |
| --- | --- | --- |
| Named traveller, studio before the trip | `src/studio.js` (815 lines), `src/identity.js`, `README.md:95` | **Partly.** Two default drivers, F6 (`godot/README.md:19`). No name, no studio. Slice 15 |
| Opening cards | `src/opening.js` | **Missing** |
| Guest room: wake, alarm, sleep | `sm.json:239-257`, `src/rooms.js`, `src/rest.js` | **Partly.** A studio at Carbon Beach with bed, coffee, shower, curtains (`godot/malibu/home.gd:36-45`). Engine makes furnished rooms from numbers (`tools/interior`) |
| Out of the door, into the car | `src/boarding.js` | **There** in Malibu (`boarding.gd`, `godot/boarding.mjs`); simpler in the engine (`ride.enter`) |
| Streets one drives and is driven on | `src/townDrive.js`, `src/townNetwork.js`; 2,713 nodes (`lab/north.md:44`) | **Missing** in Malibu (one road). **There** in the engine (`streets/network.gd`, `driver.gd`, `traffic.gd`), tried on five cities (`PLAYBOOK.md`, "Real streets") |
| Signals, cross traffic, people who cross | `src/avenueFlow.js`, `src/signalStreet.js` | **There** (`streets/signals.gd`, `signal_clock.gd`, `people/crossers.gd`; `godot/malibu/signals.gd`) |
| Parking in a marked bay | `src/parking.js`, `court.guestBay` (`sm.json:285`) | **Partly.** Malibu, written into its one road (`motor.gd`, `road.gd`); listed as not yet in the engine (`PLAYBOOK.md:74`) |
| Café: 44 dishes, table service, bites and sips, receipt and tip | `src/cafe.js`, `src/tableService.js`, `README.md:107` | **Partly.** One cold brew at a till in three presses, a bench, sips (`game.gd:114-124`, `docs/godot-counter.md`) |
| Locals with hours and lines | `sm.json` `locals`, `src/regulars.js` | **Partly.** Staff, 162 people on a beach by the hour (`people/gathering.gd`). Nobody speaks |
| Needs and the scaled clock | `src/journey.js:38-66` | **There** in Malibu (`game.gd:103-107`, `docs/malibu-needs.md`); **missing** on the road |
| Money, road pay | `src/play.js:6830` | **Partly.** A wallet in Malibu (`game.gd:109`); no pay |
| Battery, charging, services along the road | `src/powertrain.js`, `src/charger.js`, `src/services.js`, `src/roadBreak.js` | **Partly.** One forecourt in Malibu (`game.gd:140-143`); none on the road |
| Assist with passing | `src/assist.js`, `src/traffic.js` | **There** (`godot/malibu/flow.gd`, `docs/godot-traffic.md`; engine `streets/traffic.gd`) |
| 727 km of highway | `src/coast.js`, `src/streaming.js` | **Partly.** 2.9 km (Malibu) and 75 km (road) of about 727 |
| City joined to highway | Two frames and a gateway (`ARCHITECTURE.md:74-76`, `sm.json:404`, `sf.json:379`) | **Missing**, and not needed in that form: see 5.2 |
| Roadbook, pins, turn card | `src/itinerary.js`, `src/tripUI.js`, `src/wayfinding.js` | **Partly.** T with up to four places (Malibu); the engine's `streets/dash.gd` shows the streets around |
| Status bar: clock, five gauges, buttons for assist, travel, sound, camera and pause; hints for what a key does now | `src/interface.js`, `src/hud.js`, `src/roadHUD.css`; the hints are written in `src/play.js` (`5386`: "Q Order here") | **Partly.** Two lines of text, and hints through the engine's `legend.gd` and `marks.gd` (`godot/malibu/hud.gd:5-15`, `86-100`). **In work:** slice I |
| Live map: streets, car, pins, Directions | Canvas draws local roads (`src/interface.js:178,456`). Line 40 credits OpenFreeMap | **Partly.** `streets/dash.gd:98` draws the streets around the car on the car's own screen. **In work:** slice I |
| Checkpoints, Start here, players | `src/ledger.js`, `src/profiles.js` | **Missing** |
| Coast guide: 56 cards (52 places, 4 areas), 61 photographs | `src/travelGuide.js`, `pacificStories.json`, `pacificPhotos.json` | **Missing.** Key 7 takes a photograph (`interface/photo.gd`). The card is in work (slice I), what it shows is slice 16 |
| Saves | Three slots a player (`ARCHITECTURE.md:82`) | **There, twice over**: Malibu's `user://malibu-one-v1` (`game.gd:204`, `1575-1601`) and the road's (`main.gd:314-340`) |
| Hotel: desk, room, sleep, breakfast | `src/lodges.js`, `sf.json:261-297` | **Partly.** Sleeping at home in Malibu |
| San Francisco on its hills | `src/district.js`, `src/districtGrade.js`, `src/terraceFront.js` | **Missing** |
| The bridge and Fort Point | `src/bridgeForm.js`, `src/bridgeGeometry.js`, `sf.json:392` | **Missing.** `tools/streets/bridge.py` makes arches and beam decks: "A truss or a hung bridge needs another one" (`tools/landscape/README.md:71`) |
| Light, weather, sound, music | many | **There**. Visual comparison remains open |
| In a browser | Three.js and WebGL 2 | **There** for Malibu (`docs/godot-browser.md`). **Unmeasured** for a stretch |
| Touch | `src/touch.js` | **Missing** in the page; the stream has buttons |

## 5. The target architecture

### 5.1 Who owns what

| Thing | Repository and path | Format |
| --- | --- | --- |
| The game | wanderlust `places/california/game/` (`main.gd`, `hud.gd`, `ears.gd`, new `journey.gd`) | Godot 4.7.2 project, one for app and page |
| The line of the road | Keep `places/california/sources/road/line.json` for the existing leg, made by `tools/streets/route.py` for the numbered roads, with separate extensions and city legs traced from the map | `[[lon, lat], …]`, metres, date, credit |
| The cut | Frozen `game/data/road.json` plus new leg plans → assembled California manifest | `[{id, at, own, box, ends, on}]` plus tier, availability and file references |
| A stretch's plans | `sources/stretches/ID/*.json` | One plan a step (`sources/rebuild.sh`) |
| A stretch’s game data | `game/data/stretches/ID/`: `town/`, `ground.webp`, optional `growth.json`, `growth.bin`, `bridges/`, `houses/`, `swell.*`, `shore.json`, `parked.json`, `people.json` | As today. Beside it `light/` for the page |
| What a dressed place adds | `sources/stretches/ID/dress/*.json` → `game/data/stretches/ID/place/` | Rooms (`tools/interior` plans), venues, seats, counters, signs, people by the hour |
| The story | `game/data/journey.json` | Stages, checkpoints with rule and anchor, first order, start state, texts |
| Venues and menus | `game/data/venues/ID.json` | Stable id (`sm/bubueys`), stretch, door, bay, counter, seats, hours, menu, prices |
| Large data | The store folder outside Git, listed by hash in `places/california/store.json` (`tools/play/store.py`) | `ID-HASH.tar.xz` |
| Road, streets, car, traffic, light, sea, plants, houses, rooms, saves, page | atum-world `addons/anka_world/`, `tools/` | Pinned by `atum.lock.json` |
| The driving interface: status bar, map, card | atum-world `addons/anka_world/interface/`, built by the coordinating thread (slice I). Called from `godot/malibu/hud.gd` now and from `places/california/game/hud.gd` | Godot controls that are handed plain dictionaries (5.6) |
| What the interface shows | `game/data/journey.json`, `venues/ID.json`, `guide.json`, each stretch's `town/` | 5.6 |
| New and shared (5.3) | atum-world | — |
| Three.js game, Malibu | wanderlust `src/`, `godot/` | Kept as they are |

### 5.2 One frame for streets and highway

(M) The existing list runs **southbound**. Keep that order. Bixby is first, Plaskett fifteenth. Its source line already goes to Malibu Pier, 476,371 m in 8,201 points with two gaps (`sources/road/route.json`, `line.json`). The story runs the other way. For a drive north set `_way = -1` and use `road.onward(-1)`. Today G tries +1 first and reverses if it fails (`main.gd:51,206-214`). Give it an explicit direction and local targets at both ends, the café, Fort Point and the hotel. Do not send it back south on failure. Check both directions.

**Keep the old files.** (M) `tools/landscape/onward.py:159-217,375-400` seeds one row at zero. It appends names, adjusts corners against the whole list and writes plans again after fresh survey queries. Count limits the names already given. It cannot prepend. A new first row also changes what `road.onward()` does at Bixby. Regenerating all fifteen byte for byte is the wrong test.

- Freeze the old manifest, source line, plans and packs. Assemble a separate runtime list from them and two extensions. Hash the originals before and after. Never run the whole-road `swell` step over them. It deletes and rewrites files (`swell.py:175-191`). Test waves at both joins separately. Stage any necessary replacement as a versioned override.
- South of Plaskett, start `cut` with its box and own ground. Trim the line to start inside it on the intended approach. Add Plaskett's existing `at` to the new centres and discard the duplicate seed. Compare its outgoing side and aim with the old ones. Continue from Malibu toward the Incline, Berkeley and Dewey. (M) `ahead` returns nothing for a short tail (`onward.py:109-124`). Give terminal blocks explicit bounds and a real destination.
- North of Bixby, cut **outward** on a separate northbound line. Swap right and left widths. Reverse the new rows and each row's paired `ends` and `on` for assembly. In list order these mean previous, next (`road.gd:267-274`). Discard the duplicate seed. Give the first and last rows only real links. Check all boxes together for overlap, gaps along the route and matching lane position, heading and height.
- **Bixby needs a new join.** (M) Its north edge and its height grid both end at z = -2,496 m (`road.json`, `stretches/bixby/town/town.json`). There is no spare ground for a 500 m aim or the 16 m crossing delay. Try moving just the runtime ownership edge 768 m inward to -1,728 m, on the 64 m grid. (M) That cuts both Cabrillo Highway lanes 74 and 75 away from their ends (`bixby/town/network.json`). Use that edge for the seed too. Prepend the new north side and aim to Bixby's existing south pair. Test the actual crossing side and clearance first. Verify the new strip against the original map, including service roads. If this clips a landmark or the road exits elsewhere, choose another interior cut or build a replacement edge stretch. Preserve Bixby's geographic frame and remap saves on the transferred strip. Keep `tests/onward.gd` on the frozen fixture. It assumes a Bixby start and list indices.

**City blocks.** The proposed stop order is `sm_dewey`, `sm_berkeley`, `sm_incline`, Malibu, Plaskett, Bixby, `sf_sunset`, `sf_presidio`, `sf_gate`, `sf_lombard`, `sf_bush`. Treat these as place labels until the cuts work. Several can share one box. (M) The cutter looks for 3,840 m of progress along one axis. It rounds bounds to 64 m and spaces centres in multiples of 192 m. Default side margins are 1,152 and 1,408 m. `more` cannot extend an entry or exit (`onward.py:109-140,173-190`).

Try 320 m margins (G) on the city route. Trace the real turns from the street map. Keep a junction and its signals in one box, with cuts at least 40 m away (G). Traffic and routing are local. Signal phase can change at a join. A side street crossing a box edge needs its own tested return path or a visible limit. Keep Marine Drive and the Fort Point turnaround within one connected network. If a bent route overlaps itself, hand-place the boxes first. If it still fails, join a bounded town at a tested street entrance with the same ride, trip and coordinate conversion. A smaller margin cannot solve a fork.

**What can break the drive.**

- (M) `tools/streets/route.py:24-58,82-104` ignores direction, omits link classes in its query and spans gaps under 400 m. This line guides cuts only. Verify actual directed lanes, ramps and turns in `network.json`.
- (M) After `lanes.mjs`, `town.py:489-522,551-562` keeps one level. A bridge with nothing under it can drop to level zero. In country mode a path, service road or track may give way and stranded approaches can disappear. A bridge over a through street normally drops out instead. Nonzero levels, including tunnels below ground, go in `report.other_levels`. A tunnel at level zero has no bore. A successful build can leave the motorway impassable.
- Check each intended way against that report and the lane graph. For a sketch only, keep the through alignment on one level and omit conflicting roads explicitly. Block false turns. Check slopes and clearance. A real stacked junction or tunnel needs separate drivable surfaces, headroom, walls, lane links and collision tests upstream. A roof or bridge mesh alone cannot supply them.
- (M) No 2,700-house cap was found. `ground.py:79-146` combines outlines across the map. `build.py:119-188` builds the network, then scans all houses for every cell, writes walls and roofs and appends level bytes. The game reads all walls, levels and lanes before showing nearby sections (`footing.gd:44-60`, `network.gd:20-38`). Measure one dense block, then a wider strip. Record peak build memory, seconds, sections, walls, bytes, load and frame times. If needed, group houses by section and shorten boxes before dropping detail. Far hills supply no house boxes.

### 5.3 What moves into Atum World

Each is built there, proven in two settings (the road, and Malibu or the starter's invented town), and pinned here.

| # | Engine work | From | Slice |
| --- | --- | --- | --- |
| E1 | Reuse `cut` for two outward legs and assemble frozen rows plus new links (5.2). No backwards cutter | `onward.py:159-217` | R1 |
| E2 | Resolve `beside` by id before `ahead`. Select named steps and their inputs before survey queries. Add the sketch outputs of section 6 | `each` merges style only after cutting (`onward.py:294-307`) | R1 |
| E3 | Incremental web reads, joins, main-thread work and eviction across the road and its readers (5.5). Keep the native path | `road.gd`, `stretch.gd`, `later.gd`, `threads.gd` | 4a, 4 |
| E4 | `tools/play/light.py`: the light pack of a stretch (5.5), with `join.py` and `slim.py` | — | 4 |
| E5 | `journey/trip.gd`: needs, scaled clock, money, battery; `journey/itinerary.gd`: stages, checkpoints, rules `home`, `order`, `near`, `checkin`; `journey/ahead.gd`: riding ahead | `godot/malibu/game.gd:98-143`, `255`; `src/journey.js:38-66` for the numbers | 2, 3 |
| E6 | `streets/parking.gd`: a bay by itself, turning in a narrow road; `roadside/services.gd`: charge, shop, restroom at a stop | `godot/malibu/motor.gd`, `road.gd`, `game.gd:140-143`; `PLAYBOOK.md:74` | 2 |
| E7 | `people/service.gd`: counter, menu, ticket, tray, table, bites and sips; seats and counters as data | `godot/malibu/game.gd:114-124`, `people.gd`, `godot/people.mjs`; `PLAYBOOK.md:76` | 8 |
| E8 | Rooms with things to do: bed, alarm, shower, desk, key | `godot/malibu/home.gd:36-45`, `home_view.gd` | 7, 12 |
| E9 | `people/boarding.gd`: the door, the seat, each foot | `godot/malibu/boarding.gd`, `godot/boarding.mjs` | 10 |
| E10 | `tools/streets/suspension.py`: towers, cables, hangers, deck truss, approach viaducts from measures | New | 11 |
| E11 | Rows of narrow houses on a slope, from outlines and points | New: "Nobody has made rows of narrow houses from photographs" (`PLAYBOOK.md:79`) | 12, 13 |

Not moved, because the engine has its own: Malibu's `road.gd`, `flow.gd`, `recovery.gd`, `pacific.gd`, and the streaming in `scenery.gd`. Malibu's thin readers of tool output (`trees.gd`, `signals.gd`, `lot.gd`, `yards.gd`, `beach_houses.gd`, `buildings.gd`) become steps of its stretch (slice 10).

### 5.4 Saves

**Format 2** uses `Keep.new("user://game", 2, upgrade)`. (M) The version is in the ATUMKEEP header, outside the Variant dictionary (`keep.gd:36-71,90-111`). No change to the engine file. Use the same reader for the early choice of stretch and the later restore. Upgrade before filling defaults. Change neither the app's user directory nor the Bixby project name during the move.

- Body: `{stretch, at, anchor, yaw, ride, car_anchor, trip, stamps, pin, venue, photos}`. Keep `at` a Vector3. Keep `ride` empty or `{pose: Transform3D, seated, outside}` in the player's stretch frame. Use `ride.seated` for driving. Store both geographic anchors as pairs of 64-bit numbers [lon, lat]. Use stable venue and seat ids. Keep hour, day, held, rain, mileage in metres, money in cents, battery, needs, bag, orders and service progress in `trip`. Preserve unknown fields.
- On changed ownership, project each anchor into the new frames. Rebase a distant parked car too. Validate it when its ground is present. (M) `road.clear` returns true on unknown ground (`road.gd:206-209`). `ride.restore` tests room, then may park or rescue. It does not snap a clear pose to a lane (`ride.gd:327-342`). Check road support, heading, door access and venue exits. `standing` may return infinity (`footing.gd:253-268`). If needed, try a checked bay or entrance. Never accept a fallback to world zero.
- **Road v1.** (M) `user://game.auto` and `.old` contain `{hour, held, rain, stretch, at, yaw, ride}`. Earlier saves omit `stretch` (`main.gd:314-338`). Set missing stretch to **bixby** before applying new defaults. Derive anchors from the old frame. Preserve clock and rain when adding fresh trip fields. Save only after successful restore. If the stretch is absent, retain the trip and call `keep.refuse("auto", why)` on the writer. Block autosave during downloads, failed loads and transitions, including page exit. Newer or unreadable saves are not new trips.
- **Malibu.** (M) Native folders differ. Malibu sets `Wanderlust-Malibu-Native`, Bixby uses `Bixby Creek` (both `project.godot` files). Offer an explicit file import. Test web storage on the same origin and across versions. Do not depend on it being shared. Where accessible, use a separate read-only source reader, `Keep.new("user://malibu-one-v1")`, set `foreign = Keep.stored_var`, then try `all(["auto", "manual"])` newest first including backups. Current files have a v1 envelope. Only earlier raw files use the foreign reader (v0). Both have a body `version: 1` (`game.gd:1575-1609,1637-1653,1664-1689`). Never overwrite either source or an existing destination trip on import.
- Validate types and finite bounds before conversion. Use `car.origin` when driving and `feet` otherwise. Convert both through the old local frame (`godot/regions/malibu_beach/photo.json`, verify at the pier and studio). `station` alone loses lateral position and a walker away from the car. Map `driving` to `ride.seated`, not Malibu's bench flag. Convert heading, `wipers` to `wiper_mode`, supplies, paid orders and remaining portions without repeating payment. Rebuild traffic. Until Malibu is available, test conversion on fixtures and leave the original trip playable there.
- **Three.js profiles** stay separate (`godot/README.md:58`).

### 5.5 How the browser gets it

(M) What exists: `godot/browser.py` and Atum World's `tools/play/web/`: the game in pieces of up to 16 MiB that go on after a break (`pack.mjs:10`, `steady.js`), files that come later, nearest first, as parcels (`onward/later.gd`, `courier.js`), shaders made ahead from a list (`ahead.js`), a folder for each version (`publish.mjs`). Malibu asks for what lies within 2,000 m and lets go beyond 2,600 (`godot/malibu/scenery.gd:63-64`). The road reads within 3,000 m and drops at 4,200 (`onward/road.gd:39-40`).

**Three separate jobs.** A threadless export needs all three.

1. **Discover and fetch.** (M) `road.open` cuts the list at the first missing `town/town.json` and discovers hills from local files (`road.gd:77-97`). With an empty first folder it fails. Ship a small manifest with build version, available ids, hill sheets, file paths, byte counts and hashes. Distinguish absent content from a pending download. Ask for the saved stretch first. Keep the current ground through retries. Do not send a pending read to `_wait`, which cuts the list on failure (318-335).
2. **Read and show.** (M) `start` reads immediately. `fill` drains work in a loop. `cross` can force another fill and wait (`road.gd:131-195`). `_next` submits all of `Stretch.read` as one task. Hills use another (294-315,446-490). `threads.gd` special-cases headless, not web. Do not assume a worker runs off the main thread or that polling can advance a browser callback. Inline work stalls that frame. A wait for work needing a later frame cannot progress. The exact task behaviour of the export is unmeasured.
   - Use a web path advanced from each frame, including start, restore and riding ahead. Keep a cursor and stop after a small measured budget (G: start at 2 ms). Return to the browser between steps. Decode height rows in batches after inflate. Little Sur alone has 2,113 × 2,689 samples (M, `town/town.json`, `landscape/heights.gd:23-45`). Split footing and lane indexing, texture decode and upload, bridges, `take` and the first visible sections (`stretch.gd:61-86,108-186`). Time each indivisible parse, inflate, image and GLB. Split the asset offline if one call exceeds budget.
   - Step town sections, land pieces, hills, plants and fronts too (`streets/town.gd:109-161`, `landscape/land.gd:118-160`, `planting/thicket.gd:191-271`, `fronts/fronts.gd:626-642`). No synchronous drain or task wait on the page. Keep optional layers off until tested. Show a neighbour only when its visible ground and streets are ready. Slow to a stop before an unready edge. Cross once, carrying the ride, walker, camera and sound. Cancel stale work on reversal or jump.
3. **Release.** (M) `later.gd:32-59` can give bytes to a callback. `bring` instead writes a temporary PCK and mounts it. `road._leave` frees a node, with no pack release. Do not mount a PCK per stretch. Use `ask` for bounded files, validate them and stage them under a disposable versioned directory outside `user://` for path readers. Check raw image and GLB loading there. Drop late replies, release references, then delete staged files on eviction. Measure temporary bytes and heap after repeated crossings and a far jump. The app can use local files. `store.py` is build tooling, not a player download service.

**Budgets.** Targets, to be held by a test on the owner's MacBook (M2, 16 GB) in Chrome. Today's numbers are Malibu's (`docs/godot-browser.md:17-43`).

| | Today | Target |
| --- | --- | --- |
| Before one can drive | 89 MB game, 141 MB at drive in Chrome | **100 MB**: game and shared things 60, the first stretch and its place 40 |
| An hour at the wheel (88 km/h, about 18 stretches) | — | **118 MB** (G), never over 150: 18 × 6 plus 4 × 2.5. Count dressed stops too |
| The whole trip | — | about 1 GB transferred (G). Full app size unmeasured |
| Memory of the page | 2.8 GB | **1.5 GB steady, 2.0 at a line** between stretches |
| Graphics process | 1.6 GB | **1.0 GB** |
| Frame | Earlier Chrome median 33 ms, 95 of 100 within 50 to 83 | Steady 30 fps. Report median, p95, p99, worst crossing and sustained dips. Flag p95 over 50 ms or any crossing over 100 ms. Median 33 ms alone does not prove it |

(G) First memory budget in MB: engine 150, shared assets 350, three light stretches at 120 each, one place 150, hills 30. That leaves 460 for staging, temporary copies and other costs. Test a ground image 2,048 pixels wide. WebP saves transfer bytes. The raw path generates mipmaps and uploads an uncompressed texture (`landscape/ground.gd:44-52`). Count page and graphics processes separately.

| Tier and pack | To download | In memory | Where |
| --- | --- | --- | --- |
| Sketch | 1.5 MB (G) | 40 MB (G) | Both |
| Survey, light | 6 MB (G) | 120 MB | Page, and the app where installed |
| Survey, full | 28 to 79 MB in store (M, partial). App transfer unknown | 350 MB (G; 90 of it ground pictures, M) | App |
| Dressed, light | 15 MB with its place (G) | 250 MB | Page: one at a time, its neighbours stay light |

**Three can be needed.** (M) `_next` uses distance to every ownership rectangle, not list order. Near Little Sur (x = 75, z = 13 m on the source line), Bixby is 1,869 m away and Point Sur 1,971 m (`game/data/road.json`). Both are inside 3,000 m even before the 4,200 m retention margin. The 1,200 m start radius only limits initial fill. Test this point, reversals, bends and short blocks. Three is a budget assumption, not a cap. Prioritise by distance and travel direction. Reduce reach or detail under pressure. Keep all ground needed for a safe crossing. Check the four-box hill mask (`road.gd:407-414`) if more are visible.

### 5.6 The interface, and what each stage hands it

(M) Seen in three pictures of the old game that the coordinating thread took on 27 December at the story's places (`~/Wanderlust-native/work/oldgame/morning.png`, `bubueys.png`, `hotel.png`, outside Git):

- **While playing:** the logo; a status bar with the clock ("10:19 AM") and five small gauges (food, water, comfort, energy, battery); buttons Autopilot, Travel, sound, camera, pause; a map panel with the area's name ("Santa Monica", "San Francisco"), the battery ("78%"), streets, the street's name ("Bush Street"), the car as an arrow, a lettered pin (C for the café, H for the hotel), Directions and zoom; a guide card with a photograph ("1 / 3"), an address line ("1814 BERKELEY ST, SANTA MONICA"), a title, a story, a boxed note ("Chagaccino"), links and "1 / 56 visited"; a row of key hints ("Q Order here · 2 Water · 1 Chips · C Table view · E Stand · B Bag"); a line of text ("Golden Gate Hotel · Walk through the open door", `src/play.js:5276`); the credits of the map.
- **Before the trip:** a studio with the tabs Driver and Vehicle, a name, a grid of ten figures and "Custom figure", views from front, side and back, "Santa Monica → San Francisco" and "Start journey".

(M) The Godot game shows two lines of text and the engine's key hints (`godot/malibu/hud.gd:5-15`). The road game shows less.

**Who builds what.** The coordinating thread builds status bar, map and card in Atum World's `addons/anka_world/interface/` and uses them first in `godot/malibu/hud.gd` (slice I, in work). No other slice edits those files. `places/california/game/hud.gd` belongs to lane G and does one thing: it hands the controls what follows. Until the controls are pinned, it shows the same facts as text, as today, so that no slice waits for another.

**The rule.** A control knows no place, no stage and no file of the game. It is handed plain dictionaries, as `dash.show_now(now)` and `legend.show_rows(rows)` are today, in metres of the stretch one is in. The names below are a proposal; what counts is that each fact has one home.

| Control | Is handed | Which comes from |
| --- | --- | --- |
| Status bar | `{hour, gauges: [{id, value, low}], assist, sound, paused}`, five gauges in the old order | The trip (`journey/trip.gd`, E5; today `godot/malibu/game.gd:103-109`) |
| Map | `{area, street, here: [x, z, yaw], battery, lines, pins: [{id, letter, at}], route, next: {name, metres}, credit}` | `lines` and `street`: the stretch's `town/network.json`, when present. Offset each neighbour by its `at` minus `road.origin`. Slice 1 shows only the prototype and the stop list. `route`: `network.route()` inside the stretch, the next aim point from `road.onward(-1)` northbound. `credit`: `town.credit()`. No separate tile service |
| Map, whole road (the old Travel button) | The line, thinned, and the 17 checkpoints with their stamps | The assembled legs including `sources/road/line.json` (8,201 points for 476 km today (M), measure the thinned export separately); `journey.json` |
| Card | `{id, where, title, story, feature, detail, photos: [{file, author, license}], links, seen, of}` | `game/data/guide.json` (slice 16), chosen by the venue one is in or by a point and a radius |
| Key hints | Rows of key and word, as `legend.gd` takes them | `interface/keys.gd`, which holds what every key does; the word for a venue's action ("Order here") from `venues/ID.json` |
| Line of text, cards at the start and the end | `{text, seconds}`; `{kicker, title, body}` | `journey.json`, `venues/ID.json`: the texts of 3.2 |

Slice 1 writes provisional data for the interface. R1 and slices 5 and 6 replace the prototype points with measured ones. Include a **letter and a door point** for each venue (`venues/ID.json`); an **area name for each stretch**, by stretch id in `areas` in `journey.json` (the old guide has four area entries and eleven region entries, `pacificStories.json`); and the **name and point of each named stop**, which the checkpoints have.

| Stage (3.2) | Map: lines and area | Pins and stops | Card | Texts and hints |
| --- | --- | --- | --- | --- |
| 1 Wake | Streets of `sm_dewey`; "Santa Monica" | The car outside | `sm`, Santa Monica | Opening cards 1 to 3; the room's welcome; hints for bed, alarm, shower, door |
| 2 To breakfast | Streets of `sm_dewey` and `sm_berkeley`, with the route to the guest bay | C at the door of `sm/bubueys`; the bay | — | Roadbook 1, "Bubuey's · Breakfast on Berkeley Street"; next street and distance |
| 3 Breakfast | `sm_berkeley`: the alley and Berkeley Street | C; the bay; the seat taken | `blueys`: "1814 BERKELEY ST, SANTA MONICA", story, the note on the Chagaccino | The café's welcome; the seated hints as in the picture; menu, ticket, tip |
| 4 To the coast | `sm_berkeley`, `sm_incline`: Ocean Avenue and down the Incline | `incline`, `pch` | `smp`, `incline` | Roadbook 2; a line of text for each stamp |
| 5 Highway 1 | The stretch's streets and the road; the area by stretch ("Malibu", "Big Sur") | The next named stop with its distance; charger, shop and restroom of the stretch; the offer to ride ahead | Whatever lies within its radius, about 45 of the 56 | Roadbook 3 to 11; "Ride ahead to …"; a warning when a gauge is low |
| 6 San Francisco | City stretches; "San Francisco" | Fort Point | `sf` | The new stage text (3.2) |
| 7 The Golden Gate | `sf_gate` | Fort Point, 45 m | `gate`, Golden Gate Bridge | The Fort Point line |
| 8 Check in | `sf_bush`; "Bush Street" | H at the door of `sf/golden-gate` | `hotel`, "775 Bush St, San Francisco" | "Golden Gate Hotel · Walk through the open door"; the desk's welcome; the end card with the earned count out of 17 |
| 9 After | Any | The player's own | Any | — |

**Photographs on the card.** (M) Of the 61 in `pacificPhotos.json`, 58 carry a free licence, an author, the address of the original and its hash (39 CC BY-SA, 6 CC BY, 9 public domain, 4 CC0). Three do not: `blue14`, `blue19` and `blue21`, the only pictures on the Bubuey's card, are marked "Official gallery" and point to the café's own gallery. They are not ours to ship and stay out of Git and the build (section 10, row 10).

## 6. The three tiers

All three are the same stretch: one id, one box, one line through it, ends that meet their neighbours. A tier selects a recipe and its inputs.

| | Sketch | Survey | Dressed |
| --- | --- | --- | --- |
| For | Every new kilometre, in batches | Every kilometre, in batches | Places of the story and landmarks |
| Road | The map's line and lanes, bridges as plain decks between their banks | Under its yellow line from one or two summers of photographs (`straighten.py`), bridges from the inventory and the laser | As survey, with kerbs, paint, surface, signals read off the finest photograph |
| Ground | USGS at 10 m | Surveys at 1 to 3 m (`ground.py`) | Same |
| Colour | By the map's land cover: scrub, wood, sand, field, town | Aerial photograph without its sunlight (`colour.py`) | Same |
| Plants | None; woods are a darker ground | Trees and scrub where a laser saw them (`growth.py`) | Kinds from the town's own tree list where there is one |
| Houses | Boxes in the map's outlines | Roofs and heights from laser points, invented fronts in the manner of the place (`tools/houses`) | Fronts after photographs, names, lit windows, rooms one enters |
| Sea | Level plane | Swell over the surveyed bed, sound along the shore | Same |
| Who made it | Sketch recipe below | Survey steps and inspection | Somebody looked, and wrote `dress/` |
| Size in the game | 1 to 2 MB (G) | 30 to 89 MB unpacked (M, partial), light 6 (G) | Survey plus 5 to 30 (G) |
| Machine time | about 60 s (G) | about 300 s (G for new ground, based on `tools/landscape/README.md:50`) | Hours of somebody's work |

**Making a sketch** (R1). (M) `sh sources/rebuild.sh onward 200` still names only fourteen successors. `plans` asks for aerial and laser metadata before deciding what to emit and requires a photograph. `each` cannot suppress these calls. `map heights streets` alone leaves out `map/changes.json`, a possible `above` input and the required `ground.webp` (`sources/rebuild.sh`, `build.py:106-119,245-248`, `stretch.gd:61-66`).

1. Separate the cut and frame calculation from survey discovery. For a sketch, write only the map box, coarse height plan, rules and explicit corrections (empty if none). Keep `country: true` even in town for `land.bin`. Omit `above`. Use the same aligned output grid as the survey. The 10 m is source resolution. Skip hills, laser and photo requests. Build into a fresh tier directory so optional files cannot leak in.
2. Fetch and retain the dated map and hash once (`fetch.py:19-49` limits a request to 40 km² and backs off on errors). Run heights and streets. Write a small plain ground WebP first, then land colours. Check bridge decks, lane links and walkable surfaces. Omit sea until a valid bed and level exist. Load the result through the actual stretch reader. A bare polyline cannot be driven by G.
3. First prove one ordinary stretch, one dense block and one grade separation. Time and size each before scheduling more. Build serially. (M) Three simultaneous builds exhausted 8 GB (`places/bixby/README.md:61`). Big Creek's plan folder used 96 KiB on disk. Its map pack alone is 391,672 bytes. Neither predicts city cost. Keep a verified store copy before releasing local intermediates.

**The old game's data is not the sketch.** Its line is the Census line with gaps bridged, 5,405 points for 727 km (`src/data/road.json`, `DATA.md:82`): tens of metres beside the real road. A sketch on it would move when its survey came, and every stop with it. From the old game come the names and order of stops (`src/builder/pacific.json`), the story, the menu, the people, and its length as a check (727,158 m).

**Replacing a tier.** Publish the new manifest and packs together after these checks.

1. Freeze ids, frames, ownership and reference line after a join passes. Version unavoidable corrections and retain old transforms.
2. (M) Big Sur's map was up to 8 m off (`tools/landscape/README.md:55`). This is no upper bound elsewhere. Match horizontal position, grade, ground and lane links on both sides of a mixed join. Try a shared overlap with corrections blended over 200 m (G). This needs new work. `straighten.py:235` fills gaps in paint measurements. It does not blend stretch ends. Recheck both neighbours after replacement.
3. Run `tools.streets.profile` per applicable tag. (M) `profile.py:42-86` matches one exact tag, skips tunnels and tests internal connectivity only for rows with two aims. Also check intended way coverage, city legs, both carriageways, tunnel portals and actual crossings in both directions by hand, by G, on foot and from a save. A failed link stays marked missing. Never count a cut as a pass.
4. Restore a pre-upgrade save per changed stretch, including a shifted road and a car parked across a join.

## 7. Public data, by place

The planner reported small requests on 27 December 2026. Their responses are not attached. External dates, coverage, counts and licence fields below are leads, unverified in this offline review. Before use retain the publisher record, check redistribution and sample the actual footprint. Bounds alone cannot establish coverage, especially over water.

### 7.1 Along the whole road

| Source | Address | Licence | Resolution, date | Checked |
| --- | --- | --- | --- | --- |
| Streets, outlines, lanes | OpenStreetMap by Overpass, `https://overpass-api.de/api/interpreter` | ODbL | Per box, today's | Used by `tools/streets/fetch.py`; Big Creek’s map is 0.4 MB packed |
| Aerial photographs | NAIP on the Planetary Computer, `https://planetarycomputer.microsoft.com/api/stac/v1/search`, collection `naip` | Public domain | 0.6 m. Reported for Santa Monica 2024-05-06, Malibu coast 2024-05-06, San Francisco 2024-05-20; 2022, 2020, 2018 before them | Yes: three boxes, four years each |
| Laser points | USGS 3DEP, `https://s3-us-west-2.amazonaws.com/usgs-lidar-public/PROJECT/ept.json` | Public domain | See below | Yes |
| Heights of plants and roofs | 3DEP products on the Planetary Computer (`hag`, `dtm`) | Public domain, free token | 2 m | Used at Bixby (`SOURCES.md`) |
| Land and seabed | CoNED, `https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/` | Public domain | 1 to 3 m | Used (`sources/road/onward.json`, `models`) |
| Bridges | National Bridge Inventory map service | Public domain | Place to 30 m, lengths to 0.1 m | Used by `crossings.py` |
| Far hills | Sentinel-2 | Free, with a notice | 10 m | Used |

Candidate laser projects reported by the planner: `CA_LosAngeles_1_B23` (216.9 billion points; its bounds are 33.30 to 34.82° N, 119.93 to 117.64° W), `CA_LosAngeles_2_B23`, `CA_FEMA_Z4_B1_2018`, `CA_FEMA_Z4_B2_2018` and `CA_FEMA_Z4_QL1_2018` (the central coast; B2 is used for Big Sur's redwoods), `CA_SantaCruzCounty_2020` (41.8 billion), `CA_SanFrancisco_1_B23` (13.09 billion; 37.70 to 37.84° N, 122.52 to 122.33° W, check both anchorages and the actual deck returns). Not found under these names: San Mateo County, Ventura, Santa Barbara, San Luis Obispo. `onward.py:258-275,301-307` searches height-above-ground sheets and matching surface models. It does not establish point-cloud coverage. Coarse USGS terrain cannot replace missing roof, tree or bridge returns.

### 7.2 Santa Monica: Dewey Street, Bubuey's, the streets between, the Incline

(I) Inverting the tile origin, scale and 44° rotation in `geodata/extract.py:17-23` and `sm.json` puts the room frontage (2430, 2691) near 34.00969° N, 118.45631° W and the café frontage (3681, 533) near 34.03144° N, 118.46281° W. The district's `entry` is not its origin. These are fitted fronts. Check the mapped points [2431,2701] and [3685,528] (`DATA.md:427`) and the alley on the local extract before placement. No home address needs to go to a service.

| Source | Address | Licence | Resolution, date, size | Checked |
| --- | --- | --- | --- | --- |
| Building outlines with heights | LA County, `https://public.gis.lacounty.gov/public/rest/services/LACounty_Dynamic/LARIAC_Buildings_2020/MapServer/0` | County open data; **terms not read by script** | Fields `HEIGHT`, `ELEV`, `SOURCE`, `DATE_`; 2020; 1,000 rows a request | Yes: 165 outlines in a box of 0.2 km² in the south-east of Santa Monica |
| Laser points | `CA_LosAngeles_1_B23` | Public domain | 2023; the same survey gave Malibu its 13,296 trees | Yes |
| Aerial, finest | NOAA Emergency Response Imagery, `https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC{W}w{N}n.tif` | Public domain | 7 cm, 28 January 2025, sheets of 45″ named by their north-west corner | Yes: sheets exist for columns 118°27′00″ to 118°31′30″ W. Reported southern edge 34°00′45″ N. (I) The fitted room is about 310 m south of it. The café is north of it. Check the actual footprints before counting on the alley or the Incline. Columns between 118°31′30″ and Malibu's 118°39′ were not listed |
| Aerial, everywhere | NAIP | Public domain | 0.6 m, 2024-05-06 | Yes |
| Aerial, coast | NOAA Digital Coast, `CoastalCA_2009_1168` | Public domain | 0.3 m, autumn 2010 | In `SOURCES.md`; reaches inland only near the shore |
| Street trees | Santa Monica, `https://data.santamonica.gov/api/3/action/package_show?id=trees-inventory` | ODC-BY 1.0 | "over 35,000 public trees", record of 2022-10-26, CSV | Yes, metadata only |
| Signals, kerbs, meters | — | — | — | None found at that portal ("parking meter", "curb": 0 records). Read them off the 7 cm photograph, as in Malibu |
| Photographs | Wikimedia Commons | Each its own | `Category:California Incline` 37 files, `Category:Santa Monica Pier` 302. No category for Berkeley Street | Yes |
| Street-level pictures | Mapillary, KartaView | CC BY-SA 4.0 as published | — | **Not checked**: both want an account. See section 10 |
| The café's own pages | blueyskitchen.com (`DATA.md:427`) | Theirs | — | Reference only: look and measure, never in Git or a build |
| The room's listing | In `DATA.md:427` | Theirs | — | Not opened. The house from outside comes from the surveys above, as any house on the street does. Inside is invented in the manner of a Santa Monica guest room. Nothing about who lives there is collected |

### 7.3 Santa Monica to Malibu, about 17 km

| Source | Gives | Note |
| --- | --- | --- |
| `CA_LosAngeles_1_B23` and `_2_B23`, 2023 | Roofs, trees, bluff, kerbs | Before the fires of January 2025 |
| NAIP 2022 and 2024-05-06 | Colour, the yellow line | 2024 is before the fires |
| NOAA ERI, 28 January 2025, 7 cm | Road surface, paint, kerbs, signals | (M) It "shows the place as it was that week: soldiers, lorries, mud, burnt houses. Nothing of people or homes belongs in a game" (`SOURCES.md`). Use for the road and its furniture only |
| NOAA Digital Coast 2010, 0.3 m | Beaches, who is on them | As in Malibu |
| CoNED | Beach and seabed | As in Malibu |
| LARIAC Buildings 2020 | Outlines and heights | Before the fires |

The houses between Topanga and Carbon Beach as they stood before January 2025 are what these surveys hold. Which year this coast shows is the owner's to say (section 10).

### 7.4 San Francisco: the way in, the bridge, Fort Point, 775 Bush Street

| Source | Address | Licence | Resolution, date | Checked |
| --- | --- | --- | --- | --- |
| Building outlines with heights | DataSF `ynuv-fyni`, `https://data.sf.gov/resource/ynuv-fyni.json` | PDDL | From a 3D model of 2010; ground, first return and height statistics at 50 cm for each building (`hgt_mediancm`, …) | Yes: metadata and two rows. The old address data.sfgov.org now only redirects |
| Street trees | DataSF `tkzw-k3nq` | PDDL | Kind, size, place of each; corrected in place on 9 September 2026 | Yes: 105 trees in a box of 300 by 350 m around the hotel |
| Street lines | DataSF `3psu-pn9h`, "Streets – Active and Retired" | PDDL | — | Yes, metadata |
| Kerb rules | DataSF `hi6h-neyh`, "Parking regulations (except non-metered color curb)" | PDDL | June 2026 | Yes, metadata |
| Meters | DataSF `8vzz-qzz9` | PDDL | December 2026 | Yes, metadata |
| Laser points | `CA_SanFrancisco_1_B23` | Public domain | 2023, about 50 points a square metre over its box (I: 13.09 billion on roughly 260 km², not a local density measurement) | Yes |
| Aerial | NAIP | Public domain | 0.6 m, 2024-05-20 | Yes. **Nothing finer was found**; the fronts of Bush Street need photographs from the street |
| The bridge, measured drawings and photographs | Historic American Engineering Record CA-31, as `Category:Golden Gate Bridge (HAER images)` on Wikimedia Commons | Public domain | 55 files; four looked at are 1200 × 1600 to 3585 × 4955 | Yes. The Library of Congress itself (loc.gov, item ca1277, from memory) answered a script with 403: **its own record was not read** |
| The bridge, numbers | Bridge District, design and construction statistics (`DATA.md:55`) | Facts | Span 1,280 m, towers about 227 m, clearance 67 m, width 27.4 m | Already used |
| Fort Point | `Category:Fort Point National Historic Site` on Commons; National Park Service pages (`DATA.md:10`) | Each its own; many are the government's | 173 files | Yes, the count |
| Bush Street | `Category:Bush Street (San Francisco)` on Commons | Each its own | 21 files, 14 sub-categories. No category for the hotel | Yes |
| The hotel's own pages | goldengatehotel.com (`DATA.md:49`) | Theirs | — | Reference only, as before |

## 8. The order of work

All durations and batch counts are estimates (G). Re-estimate after 4a and R1. Show playable results on the MacBook in the browser. Lanes: **G** game, **B** browser, **R** road factory, **V** places that want a strong visual hand, **I** the interface, which the coordinating thread holds. G owns journey data and integrates changes to the game entry point. R owns leg plans, manifest assembly and the store. V owns dressing and venue files after slice 1. B owns the web export. I owns the engine's interface controls and Malibu HUD. Coordinate pin updates and share fixtures through the assembled game. Finish the rename and common pin at the start of 4a before other lanes edit the moved project. Run only one heavy job at a time on the mini.

| # | Lane | Slice | After | Beside |
| --- | --- | --- | --- | --- |
| 1 | G+B | Play the story with labelled cuts | — | I |
| 4a | B | First real stretch in the page | 1 | R1, 2 |
| R1 | R | Prove the two joins, city and difficult road cases | 1 | 4a, 2 |
| 2 | G | One trip: needs, money, clock, battery, stops | 1 | 4a, R1 |
| 3 | G | Saves, stamps, Start here, riding ahead | 2 | 4, 7 |
| 4 | B | Light packs and the tab's budget | 4a | 3, 7 |
| 5 | R | Extend from Plaskett through Malibu to Santa Monica | R1, 4 | 7, 8 |
| 6 | R | Extend north from Bixby through San Francisco | R1, 4 | 5 in separate batches |
| 7 | V | Dewey Street and the room | R1, 4a | 2 to 6 |
| 8 | V | Bubuey's and its alley | 2, 7 | 3 to 6 |
| 9 | V | The streets between, the Incline, 17 km of coast | 5, 8 | 10 |
| 10 | G+V | Malibu comes home | 3, 5 | 9, 11 |
| 11 | V | The bridge and Fort Point | 6 | 9, 10, 12 |
| 12 | V | Bush Street and the hotel | 6, 7 | 11 |
| 13 | V | The way into the city | 11, 12 | 10 |
| 14 | G | A whole trip, tested and told | 3, 4, 9, 10, 13 | 15, 16 |
| I | I | The driving interface: status bar, map, card. **In work, the coordinating thread** | — | all |
| 15 | I+V | The studio before the trip | 3, 4a, I | 5 to 13 |
| 16 | I+G | The guide's stories | 3, 4a, I | 5 to 13 |

### Slice 1 · Play the story with cuts (two-day time box, G)

**Ends in:** one small page. Wake at 8:06, walk from a bare guest room to the car, drive to the café, pay for the default breakfast, go north through the named stops, reach Fort Point, then walk to the hotel desk, check in and see the end card. Label the model streets and every unbuilt leg. This proves the story only.

1. Keep the Bixby project in place for this slice. Add a small story start scene in that project with its own test save prefix. Exclude the rest of the road and unused assets from the web export. Use Godot 4.7.2 Compatibility without threads. Adapt the web preset and shell from `godot/browser.py:119-157`. Include the raw town, car and story files explicitly. Use the threadless reader for the small fixture if the town task stalls. Its data step expects `MalibuOne`, `world.json` and a soil exporter (48-65,169). Do not point it at Bixby. First open a room and move in the page.
2. Use one short local street fixture for the two ends, with different venue data. Reuse the engine's town, walker and ride. See its invented maps in `tests/road.py:178-209` and plain materials in `tests/anka_onward.gd`. No streaming. Use one car, plain walls, doors, counter, bridge silhouette and desk. Keep the manual drive. Defer G and the studio.
3. Put the old order, opening cards, 16 checkpoint ids and new `bush` in `game/data/journey.json`. Add the three venue records with letters, doors, areas and texts. `game/journey.gd` drives the pin, ticket, stamps and end card. Use text until I lands. Between the two streets offer a clearly labelled advance through the missing legs, one stop per action. Keep preview progress separate. Never credit simulated mileage, road pay or production stamps for a cut.

**Accepted when:** `tests/story.gd` and one manual browser run go from the bed through a single paid breakfast and Fort Point to check-in. Check the 17 preview flags, no duplicate charge on repeat, and free roam afterwards. Record first-drive bytes, page and graphics memory and frame times. Existing saves stay untouched.

**Dropped from this estimate:** the rename, real city geometry, about 140 sketches, survey downloads, continuous G, costed riding ahead, migration and performance sign-off. If the small street slips, show the room, purchase, intervening stops and desk as interactive scenes in the page first. The drive remains open. No stream substitute.

### Slice 4a · One real stretch in the page

Move `places/bixby` to `places/california` with links and workshop scripts in a mechanical change. G and B agree the common pin (section 4) and verify the earlier setting. Use that project for all following slices. Preserve the Bixby start as a test fixture. In a minimal export bundle one local stretch first, without plants or hills. Log startup, the longest read, frame times, page and graphics memory. Add Little Sur and then Point Sur from the three in Git. Exercise the E3 path of 5.5, initially with local bytes. If one stretch stalls, split the most expensive step and measure again before scaling up.

### Slice R1 · Prove the cuts and recipes

Implement E1 and E2 in Atum World against its invented roads. Reorder or move a fixture. Assemble the two new neighbours of the frozen fifteen as in 5.2. Verify frozen hashes, including the store manifest. Restore all twelve store packs before the original `far` and `saved` tests. They require all fifteen at once (`tests/onward.gd:44-53`). The three in Git cover only the first joins. Report missing packs as untested. Drive both new joins in both directions. Build the first city block at Dewey and an interchange and tunnel sample. Record rejected ways, gaps and costs using section 6. Prove an approach to the alley. Only then name the city boxes and schedule batches.

### Slice 2 · One trip (two days)

**Ends in:** hunger, thirst, tiredness, a wallet with road pay, the battery, the scaled clock, on a test route. Try stops for charge, coffee and a restroom every 60 km (G). G pulls in when something runs low. Share the same trip and service rules with slice 3.
**Owns:** engine `journey/trip.gd`, `streets/parking.gd`, `roadside/services.gd` (E5, E6); here `game/data/services.json`, `game/journey.gd`.
**Data:** places of real charging and fuel stops along the line from the map (`amenity=charging_station`, `fuel`), names invented as before (Moonbucks).
**Accepted when:** a 100 km assisted simulation with a low starting battery stops at least once and arrives with all needs above zero; the same engine module, pinned into `godot/malibu`, passes Malibu's own suite (the earlier setting).
**Risks:** two cars for a while: Malibu's `motor.gd` and the engine's `driver.gd` park differently; only the engine's is taken forward.

### Slice 3 · Saves, stamps, Start here (a day)

**Ends in:** close and resume on a playable stretch. T shows 17 stops with "Start here" on earned, available ones. Import a Malibu fixture with its wallet and clock. Repeat at Pismo and in Malibu once those stretches exist.
**Owns:** engine `journey/itinerary.gd`, `journey/ahead.gd`. Here `game/older.gd`, `tests/saves.gd` and browser save tests. Use the existing Keep upgrade hook.
**Accepted when:** test both road v1 shapes, both Malibu envelopes, manual versus auto ordering, an older valid backup after corruption, refusal of a future version or absent stretch, and v2 sketch to survey on foot and driving. Verify import leaves source bytes intact. Reload after a page exit. Check a paid drink and a distant parked car.
**Riding ahead:** use distances and travel times from validated directed legs. Run the same trip updates as driving until the first checkpoint or required service. Compare with a fixed-speed reference run including a charge and a pay boundary. Commit the change once the destination loads and a safe parked pose is found. A failed fetch, cancellation or reload must not spend money or grant a stamp twice.

### Slice 4 · Light packs and the tab's budget

**Ends in:** the three real stretches of 4a streamed under the budgets of 5.5 on the MacBook, with the numbers in `docs/`.
**Owns:** engine E3 and `tools/play/light.py` (E4); here `godot/browser.py`, `records/runs/engines/browser/road/`.
**Accepted when:** start with no local stretch, then resume in a non-first stretch. Drive for 1,200 s in Chrome and WebKit, crossing both joins out and back. Test cold start, delayed delivery, reversal, resume and repeated eviction. Meet 5.5 without continuing memory growth. Report frames over 50 ms and fail a crossing over 100 ms. Repeat with distinct stretches for 3,600 s once available, below 150 MB. A line cut every 30 MB still arrives (`LINE=4,160,30`).
**Risks:** the light ground picture may look flat beside the full one: eight fixed views against the app, as `godot/tests/browser/pictures.py` does today.

### Slices 5 and 6 · Complete the drive, then improve the survey

**Ends in, each batch:** a longer continuous drive. Make sketches first from Plaskett south through Malibu to the Incline and Dewey, and from Bixby north through Pacifica to Fort Point and Bush Street. Prioritise the two city ends, missing links and stops. Replace each preview cut only after both directions work. Use G for the first and last 20 km. Check service spacing and battery with the real distances. Then upgrade in runs as section 6 allows.
**Owns:** `sources/stretches/ID/` for its ids, new leg plans, `store.json`, `STATE.md`.
**Accepted when:** rules 2 to 4 of section 6 hold for the batch; each stretch was looked at once from the car and its tallest thing from the side (`tools/landscape/README.md`).
**Risks:** a dropped through road or tunnel needs the upstream work in 5.2 before the continuous drive can pass. Keep heavy builds serial on the 8 GB mini. Towns: Santa Barbara, Ventura and Santa Cruz are city stretches, narrow, with houses by `tools/houses`; the first of them is a slice of its own if it does not build.

### Slice 7 · Dewey Street and the room (two days) · **strong visual hand**

**Ends in:** waking in a furnished room in morning light, a real street outside: the houses of the block with their real roofs and heights, the real trees, kerbs, parked cars, the junction of Dewey, 23rd and Walgrove.
**Owns:** `sources/stretches/sm_dewey/dress/`, `game/data/venues/sm_dewey.json`; engine E8.
**Data:** `CA_LosAngeles_1_B23`, LARIAC Buildings 2020, NAIP 2024 and three earlier years (the 7 cm photograph probably ends just north of the street), Santa Monica's tree list. The room by `tools/interior`, invented.
**Accepted when:** compare fixed views at 8:06, noon and night with the old game and matched photographs of the block where permitted. Mark inferred details. Check that one walks from the bed to the car without a wall in the way; the block's outlines lie on the photograph within a metre.
**Risks:** a private home. Only what any passer-by and any public survey sees, no name, no number plate, nothing from the listing.

### Slice 8 · Bubuey's and its alley (two days) · **strong visual hand**

**Ends in:** the alley, the court with its tables, the counter, 44 dishes, a tray brought to the table, the nine locals at their hours.
**Owns:** `sources/stretches/sm_berkeley/dress/`, `game/data/venues/sm_bubueys.json`; engine E7.
**Data:** the 7 cm photograph of January 2025 for the alley, its paint and its yard; laser points for walls and roofs; the menu and people from `src/` (`sm.json`, `src/cafe.js`). The café's own photographs for measuring only.
**Accepted when:** replay the old morning scenario in Godot. G walks from the bed, drives to the bay, orders on the patio, pays, eats and returns to the car (`README.md:101`). The same counter module serves cold brew in Malibu. Compare the alley entrance, courtyard and counter with permitted photographs at matched viewpoints. Check positions, scale, shadows and materials in motion. List visual gaps when no reference exists.
**Risks:** the likeness of a real business: the name stays Bubuey's, no logo, an original sign.

### Slice 9 · The streets between, the Incline, the coast road (two days) · **strong visual hand**

**Ends in:** the drive from the room to the pier of Malibu as a place: signals where they stand, street trees, fronts along the route, the Incline with its rail and the view opening, 17 km of beach houses and bluff.
**Owns:** `sources/stretches/sm_incline/`, the coast stretches named after R1, `dress/` of each.
**Data:** 7.2 and 7.3.
**Accepted when:** the six junctions the old game signalled (`lab/cityBuildout.md`) are checked against the photograph and signalled only where it shows masts; an assisted drive from Dewey Street to Malibu Pier needs no rescue.

### Slice 10 · Malibu comes home (two days)

**Ends in:** in the one game, Malibu looks as the Malibu game does: its 120 beach and 202 hillside buildings (11 with stock heights, `docs/godot-hillside.md:6-16`), 13,296 trees, kerbs, signals, yards, the car park, the pier, the beach day, Moonbucks, the studio.
**Owns:** `sources/stretches/malibu/dress/`, the readers in `godot/malibu/` as they become steps; engine E9.
**Data:** `godot/regions/malibu_*` as they are; each has its frame on the photograph (`godot/regions/malibu_beach/photo.json`).
**Accepted when:** repeat the old capture to measure variation. Use `compare_views.py` on fifteen matched views in the new game. Record tolerances and inspect differences. Test imported saves at the pier, in the studio and away from the parked car. Switch the page only after the continuous trip passes slice 14.
**Risks:** the largest single move. What was baked out of the Three.js game (pier deck, café shell, beach walking masks) has no source but that bake: it is carried over as meshes for this slice and listed as debt.

### Slice 11 · The bridge and Fort Point (two days) · **strong visual hand**

**Ends in:** the bridge from Marine Drive at the fort, in fog and at dusk, and the approach from the plaza. A crossing can follow the completed trip if a safe return route exists.
**Owns:** engine `tools/streets/suspension.py` (E10); `sources/stretches/sf_gate/`.
**Data:** HAER CA-31 (verify each sheet and photograph), the District's numbers, `CA_SanFrancisco_1_B23` for deck, towers, anchorages and the fort.
**Accepted when:** span, tower height, clearance and width are within 1% of the District's numbers; the deck lies within 0.3 m of independent surveyed samples where available; the view from Fort Point beside a photograph from the same spot; the same maker builds a second, invented hung bridge in the engine's tests.

### Slice 12 · Bush Street and the hotel (two days) · **strong visual hand**

**Ends in:** the 700 block of Bush Street on its real slope, the hotel's front, a lobby, a desk, a room, a bed: the end of the trip.
**Owns:** `sources/stretches/sf_bush/dress/`, `game/data/venues/sf_golden_gate.json`; engine E8, E11.
**Data:** 7.4. The old game’s eleven street runs (`sf.json`, `streetRuns`) say which fronts stood where by the map; the laser replaces their "inferred" grades and storeys.
**Accepted when:** compare the frontage and approach against measured views of Bush Street. The street’s fall from Mason to Powell is within 0.3 m of the laser’s; one walks from the kerb to the bed; checking in earns `bush` and shows the end card; waking gives breakfast.

### Slice 13 · The way into the city (two days)

**Ends in:** 19th Avenue and Park Presidio as rows of houses under trees, the tunnel, the plaza.
**Owns:** `sources/stretches/sf_sunset/`, `sf_presidio/`.
**Accepted when:** G drives from Pacifica via Fort Point to the hotel without rescue. Test the tunnel portals and stacked roads as in 5.2. Include signals and a return from the fort.

### Slice 14 · A whole trip, tested and told (a day)

**Ends in:** the roadbook with its thirteen stages, and a record of one assisted trip from the bed to the desk. The guide's stories are slice 16.
**Owns:** `tests/whole_trip.gd`, `records/runs/california/`.
**Accepted when:** one G press takes the player from bed to breakfast, along every directed leg via Fort Point to the hotel desk. The run earns 17 stamps without a cut, ride ahead or relocation, as the old one earned 16 (`lab/north.md:11`), and arrives with every need above zero, which the old one did not. Repeat the road and memory checks of slice 4 with the dressed stops. Run the focused checks, regression suite and production export before release.

### Slice I · The driving interface (in work, the coordinating thread)

**Ends in:** the Malibu game with a status bar, a map and a card in place of its lines of text, then the same three in the one game.
**Owns:** atum-world `addons/anka_world/interface/` (the three controls), `godot/malibu/hud.gd`. Nobody else edits these.
**Data:** 5.6. From this plan's side: slice 1 writes letters, door points, area names and texts; slice 2 the gauges; slice 3 the stamps for the map of the whole road; slice 16 the cards.
**Accepted when:** the controls show the right thing in two settings that differ, a town and the open road: in Malibu, and in the road game at Bixby, using a test pin 20 km away. A test without a window hands each control its dictionary and reads back the words, as `legend.gd` allows with `text`. The controls use the data the game hands them.
**Risks:** a map that draws every street of a city stretch every frame (2,713 nodes in the old Santa Monica, `lab/north.md:44`): draw it once into a picture and move that. Touch: the page has no touch controls today, and the buttons of the status bar are the first that would need them.

### Slice 15 · The studio before the trip (two days) · **strong visual hand**

**Ends in:** on a new trip, before the room: the logo, the tabs Driver and Vehicle, a name, a grid of figures to choose from, the figure turning in front of the sea at sunrise, "Santa Monica → San Francisco", "Start journey". One press starts with what is set.
**What exists:** (M) the old studio is `src/studio.js` and `src/identity.js`; its ten ready figures are listed in `src/data/rocketbox.json` (Microsoft Rocketbox, MIT). The engine already has Rocketbox adults as its cast and as drivers (`DATA.md:786`). The Godot game switches between two drivers with F6 and asks no name.
**Owns:** `game/studio.gd`, `game/data/travellers.json` (id, name shown, figure, licence). The save's `trip` gains `traveller: {name, figure}` and `vehicle`. Engine: a control for a turning figure beside a form, if the starter can use it too.
**Left out, and said so:** "Custom figure" (the old wardrobe on the MakeHuman body, `DATA.md:135`, `176`) and a second car. The Vehicle tab shows the one car there is.
**Accepted when:** a test starts a trip as "Ada" with the third figure; card 3 reads "Morning, Ada" (`src/opening.js:35-38`); that figure stands in the room and sits at the wheel; both hold after a save is read back. In Chrome the studio is on the screen before the first stretch has arrived, and the stretch is fetched while one chooses.
**Risks:** what ten whole figures weigh in the page was not measured; they come one at a time, the chosen one stays. The name is kept in the save on the player's machine and goes nowhere else.

### Slice 16 · The guide's stories (a day)

**Ends in:** the card opens by itself at Bubuey's, at the bridge, at the hotel and at each of the 56 places, with its story, its photographs and their credit, and counts "n / 56 visited".
**Owns:** `tools/guide.py` (reads `src/builder/pacificStories.json` and `pacificPhotos.json`, writes `game/data/guide.json`; can be run again), `tests/guide.gd`. Fetch photographs separately after the first drive is ready. Keep text and credits usable offline. Test offline images only for installed or cached files.
**Data:** (M) 56 entries with `title`, `where`, `story`, `source`, up to three `photos`, and for some `feature`, `detail`, `references`. They are placed in the old game's terms: 36 by the name of a destination (`target`), 11 by `region`, 4 by `area`, 4 by `venue`, 1 by a route metre (`station`). Resolve districts and venues in their own frames. Project a route station through the old line. Check every resulting point against the new map (decision 3).
**Accepted when:** every card has a venue, an area, or a point within 300 m of the new line (a test without a window); every photograph in the build has an author and one of the licences named in 5.6, shown on the card; no file marked "Official gallery" is in the build; three cards visited in a test raise the count, and the count is in the save.
**Risks:** where the 36 named destinations lie on the earth was not worked out for this plan. Whether a story quotes its source or retells it was not checked: each has a `source` and is the old game's text.

## 9. The five decisions that cost most if wrong

1. **The one game stands on the engine's long road, and Malibu is carried into it.**
   Other ways: grow `godot/malibu/` outward; or keep both road systems behind one story layer.
   Malibu's car and traffic follow one line. Its scenery combines survey data with a legacy bake. `PLAYBOOK.md:67-76` calls for moving general parking, boarding and service work upstream. The road already drives about 75 km, shifts origin and saves by stretch. Keep Malibu playable until the new game passes its views and save tests.

2. **Use the same frame in cities. Prove each join.**
   A chain is a good starting point for the through road. It does not solve loops, grade separation or cross-boundary routing. `onward/README.md:53-58` and `town.py:551-562` give the limits. Test the alley and a difficult junction in R1. If boxes fail, use a bounded town with an explicit connection as in 5.2.

3. **Tiers share line, cut and id; places are a stretch and metres, with a point on the earth beside them; the story goes by ids.**
   Other ways: one metre count along the road, as the old game had; one frame for all in 64-bit numbers.
   Why this: a metre count changes whenever the line is read better, and 64-bit builds need export templates of their own for the browser (I).
   If wrong: a save or a stamp lands in the wrong place after a rebuild. Guarded by rule 4 of section 6.

4. **Use light web files and budget for overlapping stretches.**
   The two-stretch limit was wrong. Both neighbours qualify at Little Sur (5.5). The engine reports about 90 MB of ground pictures per full stretch. The 50 MB mean covers only part of the unpacked data. Measure before choosing reach or compression. Test repeated eviction, a turn back and eight matched views in slice 4. Keep play on the owner's computer (`docs/godot-browser.md:5-9`).

5. **Keep the road at real length and make riding ahead optional.**
   Other ways: a shortened road; the old Fast travel; G alone.
   Why this: the owner asked for the whole highway; a jump skips cost and road; eight hours of watching is not finishing.
   If loading dominates, show progress on the route map. Check the cost against the same drive in slice 3. The whole-trip test never uses it.

## 10. For the owner

Work goes on with the recommendation in each row until the owner says otherwise.

| # | To decide | Recommendation |
| --- | --- | --- |
| 1 | Where the trip ends | Check-in at 775 Bush Street, with Fort Point as the stamp before it |
| 2 | Riding ahead to the next stop while the car drives itself | Yes |
| 3 | Which year the coast between Santa Monica and Malibu shows | Before the fires of January 2025, as the surveys of 2020 to 2024 have it; the 2025 photograph for the road's surface only |
| 4 | Driving over the bridge | Keep the Fort Point view and approach first, as in the old game. Defer driving across until a mapped return route works |
| 5 | The hotel's real name | As the old game: the name and address, no logo, a plain "HOTEL" sign. Bubuey's stays invented |
| 6 | An account at Mapillary or KartaView for street-level pictures of Berkeley and Bush Street | Use permitted Commons and owner pictures first. Seek approval and verify terms before creating any account |
| 7 | The owner's own photographs or videos of the room, the alley and the hotel, if there are any | The best source there is. They stay outside Git and the build and are only measured |
| 8 | Room for the road: 6.4 GiB free at review, full size unknown | Keep full packs in the Drive folder only, not mirrored on this disk; the page needs the light ones, about 1 GB |
| 9 | The new text for the way into San Francisco (3.2) | As proposed there |
| 10 | The photographs on the Bubuey's card. The old game lists three from the real café’s gallery (5.6) | Not in the game or the build. The card shows a picture taken inside the game of the alley as slice 8 builds it, and keeps the old text that names the real café as its model |

## 11. Not verified

- Whether a stretch runs in a browser tab at all, and what it weighs there. First task after the prototype in 4a.
- Every size and time marked (G), above all the sketch (1 to 2 MB, a minute) and the light pack (6 MB, 120 MB in memory).
- Whether the proposed Bixby cut and both new neighbours work in motion. Test E1 and E2 on just those joins first.
- Which through ways are lost on the actual interchanges and tunnels, and what 2,700 houses cost. Measure in R1.
- Where 2392 Dewey Street lies against the southern edge of the 7 cm photograph: reckoned from the old game's frame to a few hundred metres.
- LA County's terms for the building outlines, and the Library of Congress's own record of HAER CA-31.
- Laser cover for San Mateo, Ventura, Santa Barbara and San Luis Obispo counties.
- How much a browser keeps of a road it has already fetched, in Chrome and in Safari.
- Whether both exports see the same files on one origin. Write a synthetic Malibu trip, then read it from the new page and separately test explicit import.
- The three controls of slice I: they are not in the engine at the Malibu pin 1bc5beff or the road pin da9b3ff7 (the local engine was 950b10cf at review), so the shapes in 5.6 were proposed without seeing them.
- What the old buttons Travel and Directions and the row of tabs under the map do: seen in pictures, not read in code. `src/interface.js` and `src/hud.js` were not read line by line.
- What whole figures and the guide's 58 photographs weigh in the page, and where the guide's 36 named destinations lie on the earth.
