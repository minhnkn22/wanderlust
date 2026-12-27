# Wanderlust end to end: architecture and build plan

Written 27 December 2026 as a plan. No product code was changed. It is to be reviewed once by another model and then built from.

**Marks.** (M) measured: read in a named file, or returned by a request made today. (I) inferred from what was read. (G) guessed: a number to be replaced by a measurement in the slice that names it. Nothing was built, run in Godot or opened in a browser for this plan.

## 1. The plan in short

1. **One game.** The whole trip is one Godot project, `places/california/`, which is today's `places/bixby/` under a new name. It already stands on Atum World's long road (`onward`), its car (`streets/ride.gd`) and its saves (`interface/keep.gd`). `godot/malibu/` stays buildable and playable as it is until its content has moved, and is then retired from the page. The Three.js game is the script of the story, not a source of geometry.
2. **One road coordinate.** A place is *a stretch id and metres inside that stretch*, as Bixby's saves already have it. Santa Monica and San Francisco are stretches of the same chain: every stretch already carries a street network, so a city needs no second frame and no gateway.
3. **Three tiers of one stretch, same line, same cut, same id.** *Sketch* (map and 10 m heights, made for every kilometre in one night), *survey* (the engine's automatic pipeline, as stretches 2 to 15 are), *dressed* (looked at, with what tools cannot know). A better tier replaces a worse one without a save or the story noticing.
4. **Two packs of every stretch.** A light one for the browser (target 6 MB, 120 MB in memory) and the full one for the app (50 MB measured mean).
5. **The story is the old one,** kept in data: wake at 2392 Dewey Street at 8:06, breakfast at Bubuey's, the Incline, Highway 1, eleven stamps on the way, Fort Point, and then one more: check in at 775 Bush Street. The old game ended at Fort Point.
6. **The real distance stays.** Nothing is cut out of the road. Somebody finishes by saving and coming back, by letting the car drive, and by *riding ahead*: the same trip advanced to the next stop without being drawn.
7. **First slice:** the whole story, plain, in two days. Then four lanes side by side: game, browser, road factory, and the places that want a strong visual hand.
8. **The interface is a slice of its own and is already in work.** Much of what makes the old game look better at the story's places is on the glass, not behind it: the logo, a status bar with five gauges, a live map, a guide card with a photograph, key hints, a studio before the trip (5.6). The coordinating thread is building status bar, map and card as Godot controls in Atum World. This plan says what each stage must hand them, and puts the studio and the guide's stories in as slices 15 and 16.

## 2. What was claimed, and what the repository says

| Claim in the brief | Found |
| --- | --- |
| Malibu and Bixby are two Godot projects with different game layers | **True.** (M) Malibu: 2,900 m, route metre 15,100 to 18,000 of the *old game's* line, moved by (-15000, 0, -3000) (`godot/route.mjs:30-33`, `godot/README.md:3`). Its scenery is baked out of the Three.js game through Chromium (`godot/README.md`, "Shared data and limits"). Own road (`godot/malibu/road.gd`, 505 lines), own traffic (`flow.gd`), own car (`motor.gd`), game layer of 1,784 lines (`game.gd`). Bixby: 380 lines (`places/bixby/game/main.gd`) on the engine's `onward/road.gd`, `streets/ride.gd`, `walking/walker.gd`, `interface/keep.gd` (`main.gd:6-20`). It has no needs, money, café or home |
| All 740 km at a stretch's quality is weeks of machine time and 40+ GB | **Not what the repository says.** (M) A stretch "takes about five minutes and some 32 MB" (`atum-world/tools/landscape/README.md:50`). The twelve packed stretches in `places/bixby/store.json` are 30 to 89 MB unpacked, mean 50.0. (M) 15 stretches are 75 km, so about 5 km each. (I) The whole road with both cities is then about 155 stretches, about 140 of them new, about 7.7 GB and about 13 hours of machine time, one at a time. What is scarce is something else: the disk (**8.0 GiB free today**, `df -h /`, not 12), a look at each stretch, stretches through towns and motorway junctions (never made by `onward`), and the browser tab |
| A browser tab cannot hold much | **True, and not yet measured for a stretch.** (M) Malibu in Chrome on the M2 MacBook: pages 2.8 GB, graphics process 1.6 GB (`docs/godot-browser.md:27`). (M) Ground pictures of a stretch lie uncompressed in video memory, about 90 MB each (`onward/README.md:59`). (M) `onward/road.gd` reads the next stretch on another thread (`onward/README.md:5`); the page is exported without threads (`docs/godot-browser.md:45`, `web_nothreads_release.zip`). (M) `places/bixby/game/export_presets.cfg` has no web preset. **No stretch has ever run in a tab.** This is the first thing slice 1 tests |
| The real drive takes 8 hours | **True.** (M) One assisted run took 27,026 simulated seconds, 7.5 hours, for 741.8 km with 12 service visits and 3 charges (`lab/north.md:11`). Section 3.4 says how the old game dealt with it |

## 3. The story

### 3.1 What the old game did

(M) All of this is data in `src/builder/pacific.json` and the two district packs, with one finish function in `src/play.js`.

- **Start.** "start in the guest room at 2392 Dewey Street in Santa Monica at 8:06 am. The white Model Y is outside. The first pin is Bubuey's at 1814 Berkeley Street" (`README.md:79`). `"origin": "sm/dewey"`, `"departure": 8.1` (`pacific.json:4-5`). A new trip has $50 (`README.md:190`), food 78, water 68, energy 95, comfort 90, battery 78 (`src/journey.js:12-17`). `godot/malibu/game.gd:103-109` has the same numbers.
- **Opening.** Three title cards over the live scene, with "Skip intro" (`src/opening.js:21-38`).
- **Breakfast.** `firstStop`: venue `sm/bubueys`, seat on the patio, order `chagaccino` and `brekkie`, tip 15 (`pacific.json:74-82`). G walks to the car, drives, parks in the marked guest bay, finds a table, orders, eats some, packs the rest and heads for Highway 1 (`README.md:101`). "The first completed purchase at the breakfast stop counts at the counter or at a table" (`README.md:107`).
- **Sixteen checkpoints** (`pacific.json:84-153`): `dewey` (rule `home`), `berkeley` (rule `order`), `incline` (radius 100), `pch` (station 180, radius 165), `cross-creek`, `santa-barbara`, `pismo`, `piedras-blancas`, `ragged-point`, `gorda`, `julia-pfeiffer`, `bixby`, `point-lobos`, `santa-cruz`, `san-francisco`, `fort-point`. "Stops have independent earned flags. The world does not assume that the player moved consecutively through the list" (`ARCHITECTURE.md:80`).
- **Finish.** `"finish": "Golden Gate Bridge · Fort Point"` (`pacific.json:6`). Within 45 m of the marker (`src/play.js:1489`) `arriveFinish` shows the view, clears the pin, records name, hour and miles, and says "Golden Gate Bridge · Fort Point · N mi travelled · 7 to photograph the bay" (`src/play.js:1447-1463`). "Fort Point ends the guidance and leaves you in free roam … The bridge is scenery" (`README.md:115`). "The bridge is a viewing destination, with no crossing into Marin" (`lab/north.md:46`).
- **The hotel was not the finish.** The Golden Gate Hotel at 775 Bush Street is a lot one can enter, check into and sleep in (`src/builder/districts/sf.json:261-297`, `README.md:123`). Nothing in `pacific.json` names it.
- **The way into San Francisco was fitted, not real.** The highway ended at a gateway beside Fisherman's Wharf (`sf.json:379`, `"station": "end"`), and the stage text sends one "west via the Marina and Crissy Field" (`pacific.json:66`). "The connectors are fitted to the game highway endpoints" (`DATA.md:53`). The real Highway 1 comes in by 19th Avenue and Park Presidio.

### 3.2 The stages of the new game

One file, `places/california/game/data/journey.json`, holds this table. Triggers name a venue id or a geographic point with a radius, never a route metre or a place in a list.

| # | Stage | Place | Begins when | Earned when (checkpoint id, rule) |
| --- | --- | --- | --- | --- |
| 0 | New trip | — | No save can be read | — |
| 1 | Wake | Guest room, 2392 Dewey St, stretch `sm_dewey` | Trip begins: 8:06, standing by the bed, car parked outside | `dewey`, `home`: at once |
| 2 | To breakfast | The streets to 1814 Berkeley St | The player leaves the room, or presses G | — |
| 3 | Breakfast | Bubuey's and its alley | Car within 45 m and under 8 mph offers the bay (`README.md:103`), or on foot at the door | `berkeley`, `order`: a ticket is paid at this venue |
| 4 | To the coast | Ocean Avenue, California Incline | `berkeley` earned and the player is back in the car | `incline`, within 100 m; `pch`, within 165 m of a point 180 m along the highway |
| 5 | Highway 1 | 10 named stops, Cross Creek to Santa Cruz | `pch` earned | each by `near`, radius 150 m (G: the old default was not read) |
| 6 | San Francisco | 19th Avenue, Park Presidio | Entering the first city stretch | `san-francisco`, on entering |
| 7 | The Golden Gate | Fort Point, Marine Drive | — | `fort-point`, within 45 m |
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

One text cannot stay: stage 12, "Fisherman’s Wharf · Explore the waterfront, then head west via the Marina and Crissy Field" (`pacific.json:63-67`), describes the fitted way in. Proposed, invented here: "San Francisco · Through the park · Follow Park Presidio under the trees. The bridge is at the end of it." The Wharf stays a place one can go to later.

### 3.3 What carries over between stages

One trip, never reset by a stage: the car (which, where, battery, what lies in it), needs (food, water, comfort, energy, caffeine), money, the clock and weather, the order and what is left of it, the bag, mileage, the stamps and the photographs. (M) `godot/malibu/game.gd:255` already lists these as `KEPT`. A stage only sets the pin and may show a text.

### 3.4 Finished, and how somebody gets there

**Recommendation: the trip is finished when the player has checked in at 775 Bush Street.** Fort Point stays the sixteenth stamp and the place where the bridge is looked at, as in the old game. The check-in is the seventeenth. The owner's words name the hotel as the end of the road, and a room at the end closes the day that began in a room. The end card shows miles, days, stamps out of 17 and photographs. After it one sleeps, wakes with breakfast included (`README.md:123`) and goes where one likes.

**How the old game let somebody finish** (M):
- The road was real length: 727,158 m (`src/data/coastal.json`, `length`). Mileage and battery were never scaled; only "biological time" was: 20 game seconds a second standing and in town, 4 at speed (`src/journey.js:51-57`, `src/roadBreak.js:27-29`, `src/play.js:6826-6829`, `README.md:125`).
- G drove all of it, with automatic stops for charge, food and rest (`README.md:121`, `lab/north.md:13`).
- Autosave every 12 simulated seconds; opening the page again resumed with the car stopped (`ARCHITECTURE.md:82`, `README.md:99`).
- "**T → Checkpoints** shows all 16 stops. Use **Start here** to return to a cleared stop with your current car and supplies" (`README.md:99`, `src/ledger.js:79`). Only cleared stops.
- Travel had "Fast travel" to a pin (`src/tripUI.js:196`), and the mile slider with "Drive from here" (`src/mileMenu.js:31`, `README.md:81`). Both set the car down elsewhere at once: a cut, by the player's choice.
- Road pay of $6 per 10 miles kept the wallet alive (`src/play.js:6830`).

**What the same story needs here:**

| Need | How | Status in Godot |
| --- | --- | --- |
| Stop and come back | Save every 5 s, resume in the saved stretch at once | There (`keep.gd`; `places/bixby/README.md:28`) |
| Let the car drive | G along the whole chain, with stops when battery or a need is low | Driving there (`streets/driver.gd`, `road.onward()`); stops missing |
| **Ride ahead** | With G on, on the highway: "Ride ahead to Pismo Beach · 1 h 10 min of road". Behind a curtain with the map, the same trip is advanced by that distance at the car's own pace: odometer, battery, clock, needs, pay, a service stop if one is due. It ends parked at the next checkpoint or service, never past one. A few seconds | Missing. Replaces the old Fast travel on this route |
| Start here | At any earned checkpoint, with the present car and supplies | Missing |
| The clock | The old rates, unchanged, until a whole run says otherwise | Missing in the Bixby game; Malibu holds its clock by hand (L, O) |

Riding ahead is not a cut: every metre can be driven, the car has travelled it, and what it cost is paid. The shortest honest first trip is then about an hour and a half (G: breakfast 15 minutes, Santa Monica to Malibu by hand 15, ten hops with a look at each, the last 20 km and the city by hand). The whole of it at the wheel is 7.5 hours over as many sittings as one likes.

## 4. The old game against the Godot games

"Engine" is Atum World at the pinned commit 1bc5beff. "Malibu" is `godot/malibu/`. "Road" is `places/bixby/`.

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
| City joined to highway | Two frames and a gateway (`ARCHITECTURE.md:74-76`, `sm.json:404`, `sm.json:870`) | **Missing**, and not needed in that form: see 5.2 |
| Roadbook, pins, turn card | `src/itinerary.js`, `src/tripUI.js`, `src/wayfinding.js` | **Partly.** T with up to four places (Malibu); the engine's `streets/dash.gd` shows the streets around |
| Status bar: clock, five gauges, buttons for assist, travel, sound, camera and pause; hints for what a key does now | `src/interface.js`, `src/hud.js`, `src/roadHUD.css`; the hints are written in `src/play.js` (`5386`: "Q Order here") | **Partly.** Two lines of text, and hints through the engine's `legend.gd` and `marks.gd` (`godot/malibu/hud.gd:5-15`, `86-100`). **In work:** slice I |
| Live map: streets, car, pins, Directions | Map tiles fetched from OpenFreeMap while one plays (`src/interface.js:40`) | **Partly.** `streets/dash.gd:98` draws the streets around the car on the car's own screen. **In work:** slice I |
| Checkpoints, Start here, players | `src/ledger.js`, `src/profiles.js` | **Missing** |
| Coast guide: 56 cards (52 places, 4 areas), 61 photographs | `src/travelGuide.js`, `pacificStories.json`, `pacificPhotos.json` | **Missing.** Key 7 takes a photograph (`interface/photo.gd`). The card is in work (slice I), what it shows is slice 16 |
| Saves | Three slots a player (`ARCHITECTURE.md:82`) | **There, twice over**: Malibu's `user://malibu-one-v1` (`game.gd:204`, `1575-1601`) and the road's (`main.gd:314-340`) |
| Hotel: desk, room, sleep, breakfast | `src/lodges.js`, `sf.json:261-297` | **Partly.** Sleeping at home in Malibu |
| San Francisco on its hills | `src/district.js`, `src/districtGrade.js`, `src/terraceFront.js` | **Missing** |
| The bridge and Fort Point | `src/bridgeForm.js`, `src/bridgeGeometry.js`, `sf.json:392` | **Missing.** `tools/streets/bridge.py` makes arches and beam decks: "A truss or a hung bridge needs another one" (`tools/landscape/README.md:71`) |
| Light, weather, sound, music | many | **There**, better than the old |
| In a browser | 67 MB script | **There** for Malibu (`docs/godot-browser.md`). **Never tried** for a stretch |
| Touch | `src/touch.js` | **Missing** in the page; the stream has buttons |

## 5. The target architecture

### 5.1 Who owns what

| Thing | Repository and path | Format |
| --- | --- | --- |
| The game | wanderlust `places/california/game/` (`main.gd`, `hud.gd`, `ears.gd`, new `journey.gd`) | Godot 4.7.2 project, one for app and page |
| The line of the road | `places/california/sources/road/line.json`, made by `tools/streets/route.py` for the numbered roads, with two city legs written by hand from the map | `[[lon, lat], …]`, metres, date, credit |
| The cut | `sources/road/onward.json` → `game/data/road.json` | `[{id, at, own, box, ends, on}]` as today, plus `tier` |
| A stretch's plans | `sources/stretches/ID/*.json` | One plan a step (`sources/rebuild.sh`) |
| A stretch's game data | `game/data/stretches/ID/`: `town/`, `ground.webp`, `growth.bin`, `bridges/`, `houses/`, `swell.*`, `shore.json`, `parked.json`, `people.json` | As today. Beside it `light/` for the page |
| What a dressed place adds | `sources/stretches/ID/dress/*.json` → `game/data/stretches/ID/place/` | Rooms (`tools/interior` plans), venues, seats, counters, signs, people by the hour |
| The story | `game/data/journey.json` | Stages, checkpoints with rule and anchor, first order, start state, texts |
| Venues and menus | `game/data/venues/ID.json` | Stable id (`sm/bubueys`), stretch, door, bay, counter, seats, hours, menu, prices |
| Large data | The store folder outside Git, listed by hash in `places/california/store.json` (`tools/play/store.py`) | `ID-HASH.tar.xz` |
| Road, streets, car, traffic, light, sea, plants, houses, rooms, saves, page | atum-world `addons/anka_world/`, `tools/` | Pinned by `atum.lock.json` |
| The driving interface: status bar, map, card | atum-world `addons/anka_world/interface/`, built by the coordinating thread (slice I). Called from `godot/malibu/hud.gd` now and from `places/california/game/hud.gd` | Godot controls that are handed plain dictionaries (5.6) |
| What the interface shows | `game/data/journey.json`, `venues/ID.json`, `guide.json`, each stretch's `town/` | 5.6 |
| New and shared (5.3) | atum-world | — |
| Three.js game, Malibu | wanderlust `src/`, `godot/` | Kept as they are |

### 5.2 Cities and the highway are one chain

(M) A stretch is "ground, streets, bridges, sea, plants, those who stand there" (`onward/README.md:6`): it has a `town` with a network of lanes, footing for walkers and traffic, whether it holds one highway or a hundred streets. The chain is cut along a line, and each stretch draws 1,152 to 1,408 m of ground beside it (`tools/landscape/onward.py`, header).

So the line begins at the kerb of Dewey Street and ends before 775 Bush Street:

`sm_dewey` → `sm_berkeley` → `sm_incline` → four along the coast → `malibu` (the stretch that ends at the pier) → about 86 north-west to `plaskett` → the 14 that exist → `bixby` → about 45 north, the last of them `sf_sunset`, `sf_presidio` and `sf_gate` → `sf_lombard` → `sf_bush`.

- **No gateway.** The California Incline is a street in `sm_incline`'s map with its heights from the survey. The turn onto Highway 1 is a junction in a network.
- **A spur is inside a stretch.** Marine Drive to Fort Point is a dead end in `sf_gate`'s town. The line passes on Lincoln Boulevard.
- **The bridge is in one stretch.** `sf_gate` takes ground to the north (`more`) so that the bridge to its Marin end lies in its box. It is a `bridges/` entry made by a new maker (5.3). No fork in the chain, which the engine cannot cut yet: "A road that comes back to itself, or parts, is no list of stretches yet" (`onward/README.md:56`).
- **In a city a stretch is narrow.** `beside` goes down to 320 m each side for city stretches (I: the option exists in steps of 64; (G) about 2,700 buildings in a Santa Monica stretch instead of 10,000, from 33,228 outlines on 30 km², `lab/cityBuildout.md`). Beyond it houses are plain boxes in the far sheet.
- **Limits that stay** (`onward/README.md:51-59`): traffic runs in the stretch where one is; self-driving plans within a stretch and takes `onward()` to the next; a signal seen from both sides of a line may change phase there. In a city the lines must therefore lie in the middle of a block, never on a crossing. `onward.py` cuts on lines of 64 m; a check moves a cut that lands within 40 m of a junction.

### 5.3 What moves into Atum World

Each is built there, proven in two settings (the road, and Malibu or the starter's invented town), and pinned here.

| # | Engine work | From | Slice |
| --- | --- | --- | --- |
| E1 | `onward.py`: a chain that also grows backwards from the first stretch (`before`), so that the road north of Bixby joins the 15 that exist without cutting them again | I: today "the next begins where the road leaves it", one way only (header of `onward.py`) | 1 |
| E2 | `onward.py`: `tiers`, a named subset of `style` for each id, and `beside` for each id | I: "A part that is missing is not planned" holds for the whole style today | 1 |
| E3 | `onward/road.gd`, `stretch.gd`: a stretch read in small steps on the main thread where there are no threads, as `godot/malibu/scenery.gd:588-589` does for sections | M: threads today | 1 |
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

**Format 2**, written by `keep.gd`: `{version: 2, stretch, at, anchor: [lon, lat], yaw, ride, on_foot, trip: {hour, weather, mileage, battery, food, water, comfort, energy, caffeine, cash, bag, order, serving, …}, stamps: {id: {hour, day}}, pin, venue: {id, seat}, photos}`.

- `stretch` and `at` place somebody as today. `anchor` is the same place on the earth: if a stretch id is ever gone, the game finds the stretch that holds the anchor.
- After a stretch was built again, `town.footing.standing(at)` and `ride.restore(…, road.clear)` find the nearest place to stand and a free lane, as the road does today for "Streets may have changed since" (`places/bixby/game/main.gd:335-337`). A road that moved by 8 m costs nothing.
- Stamps and venues go by id. No save holds a route metre.
- **The road's saves of today** are format 1 of the same game: `{hour, held, rain, stretch, at, yaw, ride}` (`main.gd:314-317`). They open as they are, with a fresh trip state. The folder is renamed, the game's name in `project.godot` is not, so `user://` stays where it is.
- **Malibu's saves** (`user://malibu-one-v1.*`, `game.gd:204`): on a first start without a save of its own, the game looks for one, reads it with the reader that Malibu uses (`Keep.stored_var`, `game.gd:1643-1646`), takes over the `KEPT` fields, and turns `station` (old route metre) into a point on the earth by the old line and from there into `malibu` and metres. The old file is never written. This works only where both games share a user folder: the app, and a page at the same address (I). The Malibu page stays where it is with its trips.
- **Old browser profiles** of the Three.js game are not converted, as today (`godot/README.md:58`: "No … browser-save conversion").

### 5.5 How the browser gets it

(M) What exists: `godot/browser.py` and Atum World's `tools/play/web/`: the game in pieces of 16 MB that go on after a break (`steady.js`), files that come later, nearest first, as parcels (`onward/later.gd`, `courier.js`), shaders made ahead from a list (`ahead.js`), a folder for each version (`publish.mjs`). Malibu asks for what lies within 2,000 m and lets go beyond 2,600 (`godot/malibu/scenery.gd:63-64`). The road reads within 3,000 m and drops at 4,200 (`onward/road.gd:39-40`).

**What is new:** the page holds the game, the shared things and nothing of the road. Each stretch is one parcel, `light/ID-HASH.parcel`, asked for when it comes within 3,000 m, or at once for the stretch of the save. The app holds all light packs and fetches full ones into its own folder when the player asks for "the road in full".

**Budgets.** Targets, to be held by a test on the owner's MacBook (M2, 16 GB) in Chrome. Today's numbers are Malibu's (`docs/godot-browser.md:17-43`).

| | Today | Target |
| --- | --- | --- |
| Before one can drive | 89 MB game, 125 to 141 MB with road and people | **100 MB**: game and shared things 60, the first stretch and its place 40 |
| An hour at the wheel (88 km/h, about 18 stretches) | — | **110 MB**, never over 150: 18 light packs of 6, four sheets of far hills of 2.5 |
| The whole trip | — | about 1 GB in the page; about 8 GB if the app takes all in full |
| Memory of the page | 2.8 GB | **1.5 GB steady, 2.0 at a line** between stretches |
| Graphics process | 1.6 GB | **1.0 GB** |
| Frame | 33 ms, 95 of 100 within 50 to 83 | 33 ms, 95 of 100 within 50, the frame over a line within 100 |

How the 1.5 GB is spent (G, the first measurement is in slice 4): Godot and scripts 150; shared car, five traffic makes in their light copies, ten people, sounds, plant kit, scans at 1K: 350; two stretches at once, the one here and the next, 120 each in the light pack (ground picture compressed and 2,048 wide instead of 90 MB uncompressed); one dressed place with its rooms 150; far hills 30; the rest is room to move.

| Tier and pack | To download | In memory | Where |
| --- | --- | --- | --- |
| Sketch | 1.5 MB (G) | 40 MB (G) | Both |
| Survey, light | 6 MB (G; cut from 50) | 120 MB | Page, and the app until asked |
| Survey, full | 30 to 89 MB, mean 50 (M) | 350 MB (G; 90 of it ground pictures, M) | App |
| Dressed, light | 15 MB with its place (G) | 250 MB | Page: one at a time, its neighbours stay light |

The page never holds a third stretch: the one behind is let go before the one after next is asked for.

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
| Map | `{area, street, here: [x, z, yaw], battery, lines, pins: [{id, letter, at}], route, next: {name, metres}, credit}` | `lines` and `street`: the stretch's `town/network.json`, of the stretch here and the next, which the road holds anyway. A sketched stretch has them too, so the map works on every kilometre from slice 1. `route`: `network.route()` inside the stretch, `road.onward()` beyond it. `credit`: `town.credit()`. Nothing is fetched while one plays, unlike the old map |
| Map, whole road (the old Travel button) | The line, thinned, and the 17 checkpoints with their stamps | `sources/road/line.json` (8,201 points for 476 km today (M), so the whole line is about 100 kB (I)); `journey.json` |
| Card | `{id, where, title, story, feature, detail, photos: [{file, author, license}], links, seen, of}` | `game/data/guide.json` (slice 16), chosen by the venue one is in or by a point and a radius |
| Key hints | Rows of key and word, as `legend.gd` takes them | `interface/keys.gd`, which holds what every key does; the word for a venue's action ("Order here") from `venues/ID.json` |
| Line of text, cards at the start and the end | `{text, seconds}`; `{kicker, title, body}` | `journey.json`, `venues/ID.json`: the texts of 3.2 |

Three things in the data exist only because the interface needs them, and slice 1 writes them: a **letter and a door point** for each venue (`venues/ID.json`); an **area name for each stretch**, as a short list `areas: [{name, from}]` in `journey.json` (the old guide already names four areas and eleven regions, `pacificStories.json`); and the **name and point of each named stop**, which the checkpoints have.

| Stage (3.2) | Map: lines and area | Pins and stops | Card | Texts and hints |
| --- | --- | --- | --- | --- |
| 1 Wake | Streets of `sm_dewey`; "Santa Monica" | The car outside | `sm`, Santa Monica | Opening cards 1 to 3; the room's welcome; hints for bed, alarm, shower, door |
| 2 To breakfast | Streets of `sm_dewey` and `sm_berkeley`, with the route to the guest bay | C at the door of `sm/bubueys`; the bay | — | Roadbook 1, "Bubuey's · Breakfast on Berkeley Street"; next street and distance |
| 3 Breakfast | `sm_berkeley`: the alley and Berkeley Street | C; the bay; the seat taken | `blueys`: "1814 BERKELEY ST, SANTA MONICA", story, the note on the Chagaccino | The café's welcome; the seated hints as in the picture; menu, ticket, tip |
| 4 To the coast | `sm_berkeley`, `sm_incline`: Ocean Avenue and down the Incline | `incline`, `pch` | `smp`, `incline` | Roadbook 2; a line of text for each stamp |
| 5 Highway 1 | The stretch's streets and the road; the area by stretch ("Malibu", "Big Sur") | The next named stop with its distance; charger, shop and restroom of the stretch; the offer to ride ahead | Whatever lies within its radius, about 45 of the 56 | Roadbook 3 to 11; "Ride ahead to …"; a warning when a gauge is low |
| 6 San Francisco | City stretches; "San Francisco" | Fort Point | `sf` | The new stage text (3.2) |
| 7 The Golden Gate | `sf_gate` | Fort Point, 45 m | `gate`, Golden Gate Bridge | The Fort Point line |
| 8 Check in | `sf_bush`; "Bush Street" | H at the door of `sf/golden-gate` | `hotel`, "775 Bush St, San Francisco" | "Golden Gate Hotel · Walk through the open door"; the desk's welcome; the end card with 17 stamps |
| 9 After | Any | The player's own | Any | — |

**Photographs on the card.** (M) Of the 61 in `pacificPhotos.json`, 58 carry a free licence, an author, the address of the original and its hash (39 CC BY-SA, 6 CC BY, 9 public domain, 4 CC0). Three do not: `blue14`, `blue19` and `blue21`, the only pictures on the Bubuey's card, are marked "Official gallery" and were loaded from the café's own site while one played. They are not ours to ship and stay out of Git and the build (section 10, row 10).

## 6. The three tiers

All three are the same stretch: one id, one box, one line through it, ends that meet their neighbours. A tier is how many steps of `sources/rebuild.sh` ran.

| | Sketch | Survey | Dressed |
| --- | --- | --- | --- |
| For | Every kilometre, at once | Every kilometre, in batches | Places of the story and landmarks |
| Road | The map's line and lanes, bridges as plain decks between their banks | Under its yellow line from one or two summers of photographs (`straighten.py`), bridges from the inventory and the laser | As survey, with kerbs, paint, surface, signals read off the finest photograph |
| Ground | USGS at 10 m | Surveys at 1 to 3 m (`ground.py`) | Same |
| Colour | By the map's land cover: scrub, wood, sand, field, town | Aerial photograph without its sunlight (`colour.py`) | Same |
| Plants | None; woods are a darker ground | Trees and scrub where a laser saw them (`growth.py`) | Kinds from the town's own tree list where there is one |
| Houses | Boxes in the map's outlines | Roofs and heights from laser points, invented fronts in the manner of the place (`tools/houses`) | Fronts after photographs, names, lit windows, rooms one enters |
| Sea | Level plane | Swell over the surveyed bed, sound along the shore | Same |
| Who made it | `map heights streets` | All steps, nobody looks | Somebody looked, and wrote `dress/` |
| Size in the game | 1 to 2 MB (G) | 30 to 89 MB (M), light 6 (G) | Survey plus 5 to 30 (G) |
| Machine time | about 1 minute (G) | about 5 minutes (M, `tools/landscape/README.md:50`) | Hours of somebody's work |

**Why a sketch at all, when a survey takes five minutes.** Because the whole story must be playable before anybody has looked at 140 new stretches, because towns and motorway junctions are a kind that `onward` has not made yet and will need repairs, and because sources for a survey (20 MB of heights and the photographs, each) do not fit beside each other on this disk.

**Making the sketches** (slice 1): `sh sources/rebuild.sh onward 200`, then for each new id `sh sources/rebuild.sh ID map heights streets`, one after another. Each asks the map's server once: 30 seconds apart, so 140 take 70 minutes of waiting alone. (G) 3 to 4 hours unattended on the 8 GB mini, one at a time ("Three at once filled the memory", `places/bixby/README.md:61`). On disk: plans in Git (about 0.1 MB each, M: `sources/stretches/big_creek` is 96 kB), maps packed into the store (0.4 MB each packed, M: `big_creek_map`), game data (G) 0.3 GB. Then the ruler over the whole road (`tools.streets.profile`): it "names what is missing, what is steeper than a road can be, and whether the lanes lead from one line to the next" (`places/bixby/README.md:49`).

**The old game's data is not the sketch.** Its line is the Census line with gaps bridged, 5,405 points for 727 km (`src/data/road.json`, `DATA.md:82`): tens of metres beside the real road. A sketch on it would move when its survey came, and every stop with it. From the old game come the names and order of stops (`src/data/roadbook.json`), the story, the menu, the people, and its length as a check (727,158 m).

**Replacing a tier.** Run more steps for that id, pack, change `tier` in `road.json`. Rules:
1. Ids, boxes and the line never change. A stretch is never cut again.
2. The survey moves a road up to 8 m off the map's line (M: `tools/landscape/README.md`, "What to look at"). Surveys therefore grow in unbroken runs from the surveyed ends (Plaskett southward, Malibu both ways, Bixby northward, each city outward), so that there are at most six lines where a survey meets a sketch. At such a line the survey's corrections fade to nothing over its last 200 m (I: a small option in `straighten.py`). When the neighbour is surveyed, the first one's road steps run again.
3. After every batch: the ruler, and `tests/onward.gd` over each new line by hand, by itself, on foot and out of a saved game on each side.
4. A save made in a sketch must open in its survey: one fixture save a stretch, written before and read after.

## 7. Public data, by place

Checked on 27 December 2026 with single small requests and a plain browser name. Nothing was downloaded beyond metadata, counts and one row. "Licence" is what the publisher's record says; read it again at the address before the first use.

### 7.1 Along the whole road

| Source | Address | Licence | Resolution, date | Checked |
| --- | --- | --- | --- | --- |
| Streets, outlines, lanes | OpenStreetMap by Overpass, `https://overpass-api.de/api/interpreter` | ODbL | Per box, today's | Used by `tools/streets/fetch.py`; a stretch's map is 0.4 MB packed |
| Aerial photographs | NAIP on the Planetary Computer, `https://planetarycomputer.microsoft.com/api/stac/v1/search`, collection `naip` | Public domain | 0.6 m. (M) Santa Monica 2024-05-06, Malibu coast 2024-05-06, San Francisco 2024-05-20; 2022, 2020, 2018 before them | Yes: three boxes, four years each |
| Laser points | USGS 3DEP, `https://s3-us-west-2.amazonaws.com/usgs-lidar-public/PROJECT/ept.json` | Public domain | See below | Yes |
| Heights of plants and roofs | 3DEP products on the Planetary Computer (`hag`, `dtm`) | Public domain, free token | 2 m | Used at Bixby (`SOURCES.md`) |
| Land and seabed | CoNED, `https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/` | Public domain | 1 to 3 m | Used (`sources/road/onward.json`, `models`) |
| Bridges | National Bridge Inventory map service | Public domain | Place to 30 m, lengths to 0.1 m | Used by `crossings.py` |
| Far hills | Sentinel-2 | Free, with a notice | 10 m | Used |

Laser projects that cover the road, from the list at that address (M): `CA_LosAngeles_1_B23` (216.9 billion points; its bounds are 33.30 to 34.82° N, 119.93 to 117.64° W), `CA_LosAngeles_2_B23`, `CA_FEMA_Z4_B1_2018`, `CA_FEMA_Z4_B2_2018` and `CA_FEMA_Z4_QL1_2018` (the central coast; B2 is used for Big Sur's redwoods), `CA_SantaCruzCounty_2020` (41.8 billion), `CA_SanFrancisco_1_B23` (13.09 billion; 37.70 to 37.84° N, 122.52 to 122.33° W, so the whole bridge lies inside). Not found under these names: San Mateo County, Ventura, Santa Barbara, San Luis Obispo. `onward.py` finds what covers a box by itself; where nothing does, the USGS sheets at 10 m remain.

### 7.2 Santa Monica: Dewey Street, Bubuey's, the streets between, the Incline

Where the two places are, from the old game's own frame (I, not looked up anywhere: an address of a home is not sent to a service). The district's origin is 34.012294° N, 118.497242° W, turned by 44° (`src/builder/districts/sm.json`, `geo`); the room is at local (2430, 2691), the café at (3681, 533). That gives about 34.011° N, 118.458° W for the room and 34.033° N, 118.465° W for the café, each good to a few hundred metres. The map itself has both: "The 2392 house number and Bluey's café POI … project near [2431,2701] and [3685,528]" (`DATA.md:427`).

| Source | Address | Licence | Resolution, date, size | Checked |
| --- | --- | --- | --- | --- |
| Building outlines with heights | LA County, `https://public.gis.lacounty.gov/public/rest/services/LACounty_Dynamic/LARIAC_Buildings_2020/MapServer/0` | County open data; **terms not read by script** | Fields `HEIGHT`, `ELEV`, `SOURCE`, `DATE_`; 2020; 1,000 rows a request | Yes: 165 outlines in a box of 0.2 km² in the south-east of Santa Monica |
| Laser points | `CA_LosAngeles_1_B23` | Public domain | 2023; the same survey gave Malibu its 13,296 trees | Yes |
| Aerial, finest | NOAA Emergency Response Imagery, `https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC{W}w{N}n.tif` | Public domain | 7 cm, 28 January 2025, sheets of 45″ named by their north-west corner | Yes: sheets exist for columns 118°27′00″ to 118°31′30″ W. **Their southern edge is 34°00′45″ N.** So the café, Berkeley Street, Wilshire, Ocean Avenue and the Incline are on it (I, by the positions above), and **Dewey Street, about 34.011° N, lies just south of it or on its edge** (I). Columns between 118°31′30″ and Malibu's 118°39′ were not listed |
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
| Laser points | `CA_SanFrancisco_1_B23` | Public domain | 2023, about 50 points a square metre over its box (I: 13.09 billion on 260 km²) | Yes |
| Aerial | NAIP | Public domain | 0.6 m, 2024-05-20 | Yes. **Nothing finer was found**; the fronts of Bush Street need photographs from the street |
| The bridge, measured drawings and photographs | Historic American Engineering Record CA-31, as `Category:Golden Gate Bridge (HAER images)` on Wikimedia Commons | Public domain | 55 files; four looked at are 1200 × 1600 to 3585 × 4955 | Yes. The Library of Congress itself (loc.gov, item ca1277, from memory) answered a script with 403: **its own record was not read** |
| The bridge, numbers | Bridge District, design and construction statistics (`DATA.md:55`) | Facts | Span 1,280 m, towers about 227 m, clearance 67 m, width 27.4 m | Already used |
| Fort Point | `Category:Fort Point National Historic Site` on Commons; National Park Service pages (`DATA.md:10`) | Each its own; many are the government's | 173 files | Yes, the count |
| Bush Street | `Category:Bush Street (San Francisco)` on Commons | Each its own | 21 files, 14 sub-categories. No category for the hotel | Yes |
| The hotel's own pages | goldengatehotel.com (`DATA.md:49`) | Theirs | — | Reference only, as before |

## 8. The order of work

Each slice is a day or two and ends in something the owner opens in the browser on the MacBook. Lanes: **G** game, **B** browser, **R** road factory, **V** places that want a strong visual hand, **I** the interface, which the coordinating thread holds. A slice owns the files named; slices in different lanes touch no file in common once slice 1 has landed, except `game/data/journey.json` (lane G only) and `sources/road/onward.json` (lane R only; a dressed place writes into its own `sources/stretches/ID/dress/`). Only lane I edits the engine's `addons/anka_world/interface/` and `godot/malibu/hud.gd`. One heavy job at a time on the mini: lane R and any build queue behind each other.

| # | Lane | Slice | After | Beside |
| --- | --- | --- | --- | --- |
| 1 | all | The whole story, plain | — | — |
| 2 | G | One trip: needs, money, clock, battery, stops | 1 | 4, 5, 7 |
| 3 | G | Saves, stamps, Start here, riding ahead | 2 | 4, 5, 7, 8 |
| 4 | B | Light packs and the tab's budget | 1 | 2, 3, 5, 7 |
| 5 | R | Survey, Plaskett to Malibu: about 86, in four batches | 1 | all |
| 6 | R | Survey, Bixby to the city: about 45, in two batches | 5 | all |
| 7 | V | Dewey Street and the room | 1 | 2 to 6 |
| 8 | V | Bubuey's and its alley | 2 (E7), 7 | 3 to 6 |
| 9 | V | The streets between, the Incline, 17 km of coast | 7 | 8, 10 |
| 10 | G+V | Malibu comes home | 3, 5 | 9, 11 |
| 11 | V | The bridge and Fort Point | 6 | 9, 10, 12 |
| 12 | V | Bush Street and the hotel | 6 | 11 |
| 13 | V | The way into the city | 12 (E11) | 14 |
| 14 | G | A whole trip, tested and told | 3, 12 | 13 |
| I | I | The driving interface: status bar, map, card. **In work, the coordinating thread** | — | all |
| 15 | I+V | The studio before the trip | 1, I | 2 to 13 |
| 16 | I+G | The guide's stories | 1, I | 2 to 13 |

### Slice 1 · The whole story, plain (two days)

**Ends in:** a page on the tailnet. One wakes in a bare room on Dewey Street at 8:06, reads the three cards, walks to the car, drives or is driven through sketched streets to a counter on Berkeley Street, pays for the first order, drives down the Incline and north. The road is whole to San Francisco: sketched where nothing better exists, the 15 real stretches in between. G drives; "ride ahead" hops from stamp to stamp. At Fort Point the stamp, on Bush Street a desk, a key, the end card with 17 stamps.

In this order, and each step is worth having without the next:
1. **A stretch in a tab** (half a day; this is the test of the whole plan). The Bixby stretch and Little Sur through `godot/browser.py` and the engine's web tools, in Chrome on the MacBook: frame, memory of page and graphics process, the frame over the line. Needs E3. *If it does not hold within the half day:* the slice goes on in the app, the owner sees it through the stream that already serves the road (`places/bixby/STATE.md`, port 8449), and slice 4 moves in front of slice 2.
2. `git mv places/bixby places/california`, links and `records/workshop` scripts follow. No other change in that commit.
3. The line: `route.json` `to` moves to the foot of the Incline; two city legs by hand (Dewey Street to the Incline over Berkeley Street; the bridge plaza to Bush Street over Lincoln, Lombard and Van Ness, about 20 points each, off the map); the line north of Bixby to the plaza by `route.py`. E1, E2.
4. `rebuild.sh onward`, then the sketch steps for each new id, overnight. The ruler.
5. `game/data/journey.json` from `pacific.json` with the seventeenth checkpoint, `game/journey.gd` (stages, pin, cards, stamps, end card), three bare venues (`venues/sm_dewey.json`, `sm_bubueys.json`, `sf_golden_gate.json`): a floor, a door, one thing to press. What the interface needs (5.6) is in these files from the first day: a letter and a door point for each venue, the area names, the texts. `game/hud.gd` shows them as text until the controls of slice I are pinned, then hands them over.
6. Riding ahead in its plainest form: distance, clock, battery.

**Owns:** `places/california/**` (new: `game/journey.gd`, `game/data/journey.json`, `game/data/venues/`, `tests/story.gd`), `godot/browser.py` or a copy for this game. Engine: E1, E2, E3.
**Data:** Overpass (140 boxes), USGS 10 m heights. Nothing else.
**Accepted when:** `tests/story.gd` plays from waking to the end card without a relocation, headless, with every hop by riding ahead, and a second run drives the first 20 km and the last 20 km by G with no hop. The ruler names no missing piece. `tests/onward.gd` passes on the 15 old stretches as before. A save of today's road game opens. In Chrome: one can drive after 100 MB, and the page's memory is written down.
**Risks:** E3 (above). E1 changes how the chain is cut: the 15 stretches must come out of `onward` byte for byte as they are, and a test says so. Motorway junctions and city blocks in `streets.build`: a stretch that fails is left as road on bare ground from the line alone and named in `STATE.md`; the story must not wait for it. The disk: 8.0 GiB free; maps go into the store as they are made.

### Slice 2 · One trip (two days)

**Ends in:** hunger, thirst, tiredness, a wallet with road pay, the battery, the scaled clock, on the whole road. Stops for charge, coffee and a restroom about every 60 km, plain forecourts for now; G pulls in when something runs low, and riding ahead does the same.
**Owns:** engine `journey/trip.gd`, `streets/parking.gd`, `roadside/services.gd` (E5, E6); here `game/data/services.json`, `game/journey.gd`.
**Data:** places of real charging and fuel stops along the line from the map (`amenity=charging_station`, `fuel`), names invented as before (Moonbucks).
**Accepted when:** an assisted run of 100 km stops at least once and arrives with all needs above zero; the same engine module, pinned into `godot/malibu`, passes Malibu's own suite (the earlier setting).
**Risks:** two cars for a while: Malibu's `motor.gd` and the engine's `driver.gd` park differently; only the engine's is taken forward.

### Slice 3 · Saves, stamps, Start here (a day)

**Ends in:** closing the tab at Pismo and opening it there; T shows 17 stops with "Start here" on the earned ones; a Malibu trip of today opens in the new game with its wallet and clock.
**Owns:** engine `journey/itinerary.gd`, `journey/ahead.gd`, `interface/keep.gd` (format 2); here `game/older.gd`, `tests/saves.gd`, `godot/tests/browser/keep.mjs` for this page.
**Accepted when:** fixtures of all three older kinds open (road format 1, Malibu version 1, a format 2 from a sketch read after its survey); a broken newest save falls back to the one before.

### Slice 4 · Light packs and the tab's budget (two days)

**Ends in:** the page of slice 1 under the budgets of 5.5 on the MacBook, with the numbers in `docs/`.
**Owns:** engine `tools/play/light.py` (E4), `onward/later.gd`; here `godot/browser.py`, `records/runs/engines/browser/road/`.
**Accepted when:** a drive of 20 minutes over four lines in Chrome and in Safari's engine holds 1.5 GB and 1.0 GB, 33 ms in the middle, no frame over 100 ms at a line; an hour's worth of stretches is under 150 MB; a line cut every 30 MB still arrives (`LINE=4,160,30`).
**Risks:** the light ground picture may look flat beside the full one: eight fixed views against the app, as `godot/tests/browser/pictures.py` does today.

### Slices 5 and 6 · The survey tier (a batch of about 20 a day)

**Ends in, each batch:** 100 km more of surveyed coast in the page, from Plaskett south to Malibu (Gorda, Ragged Point, Piedras Blancas, San Simeon, Morro Bay, Pismo, Lompoc, Gaviota, Santa Barbara, Ventura, Point Mugu), then from Bixby north (Carmel, Monterey, Santa Cruz, Half Moon Bay, Pacifica).
**Owns:** `sources/stretches/ID/` for its ids, `sources/road/onward.json`, `store.json`, `STATE.md`.
**Accepted when:** rules 2 to 4 of section 6 hold for the batch; each stretch was looked at once from the car and its tallest thing from the side (`tools/landscape/README.md`).
**Risks:** this is mostly waiting, and the 8 GB mini does nothing else heavy meanwhile. Towns: Santa Barbara, Ventura and Santa Cruz are city stretches, narrow, with houses by `tools/houses`; the first of them is a slice of its own if it does not build.

### Slice 7 · Dewey Street and the room (two days) · **strong visual hand**

**Ends in:** waking in a furnished room in morning light, a real street outside: the houses of the block with their real roofs and heights, the real trees, kerbs, parked cars, the junction of Dewey, 23rd and Walgrove.
**Owns:** `sources/stretches/sm_dewey/dress/`, `game/data/venues/sm_dewey.json`; engine E8.
**Data:** `CA_LosAngeles_1_B23`, LARIAC Buildings 2020, NAIP 2024 and three earlier years (the 7 cm photograph probably ends just north of the street), Santa Monica's tree list. The room by `tools/interior`, invented.
**Accepted when:** fixed views at 8:06, noon and night beside the old game's and beside photographs of such streets; one walks from the bed to the car without a wall in the way; the block's outlines lie on the photograph within a metre.
**Risks:** a private home. Only what any passer-by and any public survey sees, no name, no number plate, nothing from the listing.

### Slice 8 · Bubuey's and its alley (two days) · **strong visual hand**

**Ends in:** the alley, the court with its tables, the counter, 44 dishes, a tray brought to the table, the nine locals at their hours.
**Owns:** `sources/stretches/sm_berkeley/dress/`, `game/data/venues/sm_bubueys.json`; engine E7.
**Data:** the 7 cm photograph of January 2025 for the alley, its paint and its yard; laser points for walls and roofs; the menu and people from `src/` (`sm.json`, `src/cafe.js`). The café's own photographs for measuring only.
**Accepted when:** the old morning test passes here: G from the bed to a paid breakfast and back to the car (`lab/morning.md`); the same counter module serves the cold brew in Malibu.
**Risks:** the likeness of a real business: the name stays Bubuey's, no logo, an original sign.

### Slice 9 · The streets between, the Incline, the coast road (two days) · **strong visual hand**

**Ends in:** the drive from the room to the pier of Malibu as a place: signals where they stand, street trees, fronts along the route, the Incline with its rail and the view opening, 17 km of beach houses and bluff.
**Owns:** `sources/stretches/sm_incline/`, the four coast stretches, `dress/` of each.
**Data:** 7.2 and 7.3.
**Accepted when:** the six junctions the old game signalled (`lab/cityBuildout.md`) are checked against the photograph and signalled only where it shows masts; an assisted drive from Dewey Street to Malibu Pier needs no rescue.

### Slice 10 · Malibu comes home (two days)

**Ends in:** in the one game, Malibu looks as the Malibu game does: its 322 measured houses, 13,296 trees, kerbs, signals, yards, the car park, the pier, the beach day, Moonbucks, the studio.
**Owns:** `sources/stretches/malibu/dress/`, the readers in `godot/malibu/` as they become steps; engine E9.
**Data:** `godot/regions/malibu_*` as they are; each has its frame on the photograph (`godot/regions/malibu_beach/photo.json`).
**Accepted when:** Malibu's fifteen fixed views, taken in the new game, lie within the tolerance of `compare_views.py` of the Malibu game's; a Malibu save opens in place. Then the page points at the one game.
**Risks:** the largest single move. What was baked out of the Three.js game (pier deck, café shell, beach walking masks) has no source but that bake: it is carried over as meshes for this slice and listed as debt.

### Slice 11 · The bridge and Fort Point (two days) · **strong visual hand**

**Ends in:** the bridge from Marine Drive at the fort, in fog and at dusk, and a drive over it to the north tower.
**Owns:** engine `tools/streets/suspension.py` (E10); `sources/stretches/sf_gate/`.
**Data:** HAER CA-31 (55 public-domain sheets and photographs), the District's numbers, `CA_SanFrancisco_1_B23` for deck, towers, anchorages and the fort.
**Accepted when:** span, tower height, clearance and width are within 1% of the District's numbers; the deck lies within 0.3 m of the laser's; the view from Fort Point beside a photograph from the same spot; the same maker builds a second, invented hung bridge in the engine's tests.

### Slice 12 · Bush Street and the hotel (two days) · **strong visual hand**

**Ends in:** the 700 block of Bush Street on its real slope, the hotel's front, a lobby, a desk, a room, a bed: the end of the trip.
**Owns:** `sources/stretches/sf_bush/dress/`, `game/data/venues/sf_golden_gate.json`; engine E8, E11.
**Data:** 7.4. The old game's eleven street runs (`sf.json`, `streetRuns`) say which fronts stood where by the map; the laser replaces their "inferred" grades and storeys.
**Accepted when:** the street's fall from Mason to Powell is within 0.3 m of the laser's; one walks from the kerb to the bed; checking in earns `bush` and shows the end card; waking gives breakfast.

### Slice 13 · The way into the city (two days)

**Ends in:** 19th Avenue and Park Presidio as rows of houses under trees, the tunnel, the plaza.
**Owns:** `sources/stretches/sf_sunset/`, `sf_presidio/`.
**Accepted when:** an assisted drive from Pacifica to the hotel needs no rescue, with signals.

### Slice 14 · A whole trip, tested and told (a day)

**Ends in:** the roadbook with its thirteen stages, and a record of one assisted trip from the bed to the desk. The guide's stories are slice 16.
**Owns:** `tests/whole_trip.gd`, `records/runs/california/`.
**Accepted when:** the run earns 17 stamps without a relocation, as the old one earned 16 (`lab/north.md:11`), and arrives with every need above zero, which the old one did not.

### Slice I · The driving interface (in work, the coordinating thread)

**Ends in:** the Malibu game with a status bar, a map and a card in place of its lines of text, then the same three in the one game.
**Owns:** atum-world `addons/anka_world/interface/` (the three controls), `godot/malibu/hud.gd`. Nobody else edits these.
**Data:** 5.6. From this plan's side: slice 1 writes letters, door points, area names and texts; slice 2 the gauges; slice 3 the stamps for the map of the whole road; slice 16 the cards.
**Accepted when:** the controls show the right thing in two settings that differ, a town and the open road: in Malibu, and in the road game at Bixby, where there is no venue and the next stop is 20 km off. A test without a window hands each control its dictionary and reads back the words, as `legend.gd` allows with `text`. Nothing is fetched while one plays.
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
**Owns:** `tools/guide.py` (reads `src/builder/pacificStories.json` and `pacificPhotos.json`, writes `game/data/guide.json`; can be run again), `tests/guide.gd`. A card's photographs travel in the parcel of the stretch that holds its place, so they weigh nothing at the start and are there offline.
**Data:** (M) 56 entries with `title`, `where`, `story`, `source`, up to three `photos`, and for some `feature`, `detail`, `references`. They are placed in the old game's terms: 36 by the name of a destination (`target`), 11 by `region`, 4 by `area`, 4 by `venue`, 1 by a route metre (`station`). Each becomes a venue id, an area, or a point on the earth with a radius (decision 3), through the old game's line as in 5.4.
**Accepted when:** every card has a venue, an area, or a point within 300 m of the new line (a test without a window); every photograph in the build has an author and one of the licences named in 5.6, shown on the card; no file marked "Official gallery" is in the build; three cards visited in a test raise the count, and the count is in the save.
**Risks:** where the 36 named destinations lie on the earth was not worked out for this plan. Whether a story quotes its source or retells it was not checked: each has a `source` and is the old game's text.

## 9. The five decisions that cost most if wrong

1. **The one game stands on the engine's long road, and Malibu is carried into it.**
   Other ways: grow `godot/malibu/` outward; or keep both road systems behind one story layer.
   Why this: Malibu's scenery exists only as a bake out of the Three.js game for 2.9 km, its road, traffic and car are written for one line, and the engine's own playbook lists them as things to replace (`PLAYBOOK.md:67-76`). The road game already drives 75 km, moves the world's zero, and saves by stretch. A hybrid would keep two cars and two traffics for good.
   If wrong: Malibu looks worse in the one game than in its own for longer than hoped. Kept small by leaving the Malibu game untouched and playable until slice 10 passes its views.

2. **A city is stretches of the same chain, not a district with a gateway.**
   Other ways: the old game's two frames (`ARCHITECTURE.md:74-76`); a separate scene behind a curtain.
   Why this: one coordinate, one save, one streaming, and the join that took the old game a hand-fitted connector at each end is an ordinary junction.
   If wrong: a city stretch is too heavy for a tab, or a signal changes phase at a line. Way back: narrower `beside`, lines moved off junctions, and at worst a city stretch that is larger than 3.84 km and stands alone, which `stretch.gd` allows ("A place of one stretch can use it alone").

3. **Tiers share line, cut and id; places are a stretch and metres, with a point on the earth beside them; the story goes by ids.**
   Other ways: one metre count along the road, as the old game had; one frame for all in 64-bit numbers.
   Why this: a metre count changes whenever the line is read better, and 64-bit builds need export templates of their own for the browser (I).
   If wrong: a save or a stamp lands in the wrong place after a rebuild. Guarded by rule 4 of section 6.

4. **The page gets a light pack of every stretch and never holds three.**
   Other ways: one pack for app and page, as Malibu does today; a video stream.
   Why this: the full pack is 50 MB for 5 km, a gigabyte an hour, with 90 MB of ground pictures each in video memory; the owner ruled the stream out on 27 December (`docs/godot-browser.md:5-9`).
   If wrong: the page looks poorer than the app in a way that shows. Guarded by the eight views of slice 4.

5. **The road keeps its real length, and what shortens the evening is riding ahead.**
   Other ways: a shortened road; the old Fast travel; G alone.
   Why this: the owner asked for the whole highway; a jump skips cost and road; eight hours of watching is not finishing.
   If wrong: riding ahead feels like a loading screen between postcards. Then hops get shorter and show the road from above as it passes; the state they advance is the same.

## 10. For the owner

Work goes on with the recommendation in each row until the owner says otherwise.

| # | To decide | Recommendation |
| --- | --- | --- |
| 1 | Where the trip ends | Check-in at 775 Bush Street, with Fort Point as the stamp before it |
| 2 | Riding ahead to the next stop while the car drives itself | Yes |
| 3 | Which year the coast between Santa Monica and Malibu shows | Before the fires of January 2025, as the surveys of 2020 to 2024 have it; the 2025 photograph for the road's surface only |
| 4 | Driving over the bridge | Yes, to the north tower and back, in slice 11; the old game only looked at it |
| 5 | The hotel's real name | As the old game: the name and address, no logo, a plain "HOTEL" sign. Bubuey's stays invented |
| 6 | An account at Mapillary or KartaView for street-level pictures of Berkeley and Bush Street | One free account that is not personal, its token kept on this Mac only. Without it: Commons, and the owner's own pictures |
| 7 | The owner's own photographs or videos of the room, the alley and the hotel, if there are any | The best source there is. They stay outside Git and the build and are only measured |
| 8 | Room for the road: 8.0 GiB are free on the mini, the full road is about 8 GB | Keep full packs in the Drive folder only, not mirrored on this disk; the page needs the light ones, about 1 GB |
| 9 | The new text for the way into San Francisco (3.2) | As proposed there |
| 10 | The photographs on the Bubuey's card. The old game shows three from the real café's own gallery, loaded from the café's site (5.6) | Not in the game or the build. The card shows a picture taken inside the game of the alley as slice 8 builds it, and keeps the old text that names the real café as its model |

## 11. Not verified

- Whether a stretch runs in a browser tab at all, and what it weighs there. First task of slice 1.
- Every size and time marked (G), above all the sketch (1 to 2 MB, a minute) and the light pack (6 MB, 120 MB in memory).
- Whether `onward.py` can grow backwards and take tiers with small changes (E1, E2): read in its header, not in its code.
- Whether `streets.build` makes a motorway junction or 2,700 city houses in one stretch.
- Where 2392 Dewey Street lies against the southern edge of the 7 cm photograph: reckoned from the old game's frame to a few hundred metres.
- LA County's terms for the building outlines, and the Library of Congress's own record of HAER CA-31.
- Laser cover for San Mateo, Ventura, Santa Barbara and San Luis Obispo counties.
- How much a browser keeps of a road it has already fetched, in Chrome and in Safari.
- That a page at another address cannot read Malibu's trips: inferred from how browsers keep data by address.
- The three controls of slice I: they are not in the engine at the pinned commit (the lock names 1bc5beff, the engine's folder stood at 950b10cf today), so the shapes in 5.6 were proposed without seeing them.
- What the old buttons Travel and Directions and the row of tabs under the map do: seen in pictures, not read in code. `src/interface.js` and `src/hud.js` were not read line by line.
- What whole figures and the guide's 58 photographs weigh in the page, and where the guide's 36 named destinations lie on the earth.
