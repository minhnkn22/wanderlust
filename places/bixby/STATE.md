# Where the work stands

## All 17 stops playable & King City Supercharger hub · 2 January 2027

All 9 formerly dormant coastal stops (Malibu Pier, Santa Barbara Stearns Wharf, Pismo Beach, Piedras Blancas, Ragged Point Inn, Gorda, King City Supercharger & Diner, Point Lobos, and Santa Cruz West Cliff Lighthouse) are now playable via the shared data-driven `story/places/attraction.gd` runtime (`data/story/attractions/*.json` + Opus-authored `story/places/attractions/*_visual.gd`). Passed all 65 checks in `tests/checks.json` (including new `tests/attractions.gd` 48/48), Chrome WebGL2 checks across all 9 sites, and Claude Opus 5.6's two-pass visual GO ([record](../../records/runs/california-all-attractions/README.md)).

**Queued next:**
- Pin Atum World Round 12 (`bc7e816d`, which includes Round 10's Santa Monica sloped-lawn fix, Round 11's opt-in browser budgets, and Round 12's `road.exclude_foliage` + `beam_shadows` APIs so our game-side workarounds can be replaced with the shared engine APIs).
- Add an **Outfit picker** to the traveller chooser (and mid-trip wardrobe switching) so any chosen face can wear any compatible outfit pack independently of face selection.

## Seventh and eighth rounds of the engine · 2 January 2027

Pinned Atum World `b35a4242` ([#157](https://github.com/anka-ventures-labs/atum-world/pull/157), [#158](https://github.com/anka-ventures-labs/atum-world/pull/158)) and refreshed `tools/story_programs.json.xz` (`2,079` programs, `0` missed on ordinary start). All 64 checks of `tests/checks.json`, live IDB-wipe save recovery from `keep.gd`'s `localStorage` mirror, Dewey Street 60 fps (`16.8 ms` max) and Opus's two-pass visual review passed ([record](../../records/runs/california-eighth-round/README.md)). Logged pre-existing `lawn.gdshaderinc` missing-uniform defect (`reads`/`heights`/`level`) upstream to Atum World.

## Sixth round of the engine · 2 January 2027

Pinned Atum World `2dd1484d` ([#155](https://github.com/anka-ventures-labs/atum-world/pull/155), [#156](https://github.com/anka-ventures-labs/atum-world/pull/156), landed on `main` at `9ee30b25`). Replaced local cruise control, bay approach (`story/approach.gd` removed), progressive bay search, charger selection, legacy save import, room/venue acoustics and corridor crossings with the shared engine implementations. Kept `story/shell.gd`, single-scene streaming lookahead, v1-to-v2 save steps and moving-origin cues local. All 64 checks of `tests/checks.json`, Chrome audio/driving/FPS/save checks and Opus's visual review passed ([record](../../records/runs/california-sixth-round/README.md)).

## What the playtest left over · 2 January 2027

**Doors have a top.** Everything that stops a walker in a venue is two metres high, and the camera went over it: over the café's door, and through the walls beside it. A venue's scene now has a group `Overheads` beside `Solids`, boxes in the same form, and `game/story/shell.gd` gives them to `ground.overheads` ([Atum World #152](https://github.com/anka-ventures-labs/atum-world/pull/152)). Nobody walks into them, and the eye stays below. The café has its front, its arch, its walls above two metres and its ceiling (`make.py place`), the house on Dewey Street the walls over its three doors (`room.py ... plan`). A new venue needs them where a door is. `tests/under_doors.gd` walks the camera through both, with and without.

**R leads on.** `_back_on_the_road()` in `game/story.gd` asks for the nearest lane from which the trip goes on. In Santa Monica 850 of 5,576 lanes lead nowhere. Whoever steered goes on steering. `tests/side_road.gd`.

**What lies further on is not read before it is there.** `_rows()` in `game/story/through.gd` and `_surface_files()` in `game/story.gd` wait for the files of a scene.

**The café's card** shows the real place: a piece of the aerial survey that NOAA flew on 28 January 2025, in the public domain. No free photograph from the street was found on Wikimedia Commons, Openverse, KartaView or Panoramax. The café's own are its property, and neither its site nor its Instagram profile may be framed. Mapillary may have some, which needs a free key. `web/make/photos.py --only=ID` makes one card without fetching the others.

## The road goes on · 2 January 2027

The surveyed road comes in pieces of 3.5 km. Only the next one used to be fetched, so the road ended wherever the line did. `_look_ahead()` in `game/story.gd` now names the next 24 (or the next two detailed ones), over the end of a scene and with the parcels of the next scene, and the page keeps them ([Atum World #151](https://github.com/anka-ventures-labs/atum-world/pull/151)). `tests/road_ahead.gd` goes along the whole coast both ways and checks that each stretch is named before somebody gets there. Houses and plants of the detailed road that are fetched only near by are not in the list: without a line they are missing, the road is not.

Nothing jumps ahead for the player any more: N is gone. `act("advance")` remains for the tests, and for the autopilot only where no road leads on. While the next stretch is coming `waits_for_road()` holds it back. R tries again after a place has failed to load.

A scene is left anywhere between the circle of its exit and the last of its road (`crossing()` in `game/story/through.gd`).

The writing was gone over again in `sources/words/words.json`. Nobody in it has a name that the player has not been told.

## Take your time · 2 January 2027

An opening film, a traveller of one's own, the house with its host, G for the whole trip, a cruising speed, arrows on foot and a screen in the car. [The log](../../DEVELOPMENT_LOG.md) says what each is and what went wrong on the way. `tests/take_time.gd` has a part for each of them.

People with faces come from private packs in the folder of `WANDERLUST_CAST`: the host, ten travellers, five people at Bubuey's and the hotel's reception. Without it everybody is a Rocketbox figure. [CAST.md](CAST.md) says how to build with them, what they cost and what is still plain. The people at the viewpoints have not been exchanged.

Next, one at a time: Atum World's [#148](https://github.com/anka-ventures-labs/atum-world/pull/148) brings `vehicles/manoeuvre.gd` (`driver.turn_round()` and parking), `walking/surface.gd` (the ground under the shoes) and `weather/sea_mist.gd`. This place has its own way of parking at a view and its own mist. Compare, keep the better one and put it there.

Looking for a way on foot is slow among walls: about 2.5 ms for one place looked at in the hotel, on the Linux machine. Here the traveller waits a moment at the desk before taking the stairs. `walking/footpath.gd` asks `opens()` eight times for each place, over every block of the house. That belongs mended in Atum World.

## Late light on the cliffs · 1 January 2027

The full story and Incline starts now both reach Bixby in low light in the [continuous native checks](../../records/runs/california-golden-hour/README.md). Pismo is an authored break at an existing charge point. The site data controls its duration. Use G when the full-charge prompt appears to leave immediately. The [through-road recipe](sources/through/README.md#checks-and-limits) describes the timing and registration. Run `tests/pull_in.gd` normally and again with `-- decline` to exercise both responses.

## The clear view and the walks · 1 January 2027

The [evening version](../../records/runs/california-evening/README.md) is installed as California Journey. U stays in effect across normal map changes, in either direction. H still opens help. The [browser observer](tools/drive_to_hotel.mjs) now has `--story` for an entire day, `--breakfast` for the first walk and meal, and `--night --story` for parking and walking up to the room. Its [on-foot controls](tools/story_on_foot.mjs) are test inputs only. Two real-time short browser visits and the accelerated native route serve different purposes. Keep both when changing a door, a curb or a stop.

## Evening drive · 31 December 2026

The [Atum World pin](atum.lock.json) includes curved bridge approaches, shared window colours, a dipped beam for the web and a fix for sharing seated drivers between cars. The [Fort Point sheet](sources/stretches/sf_gate/README.md#marin-approach--31-december-2026) regenerates the installed geometry with this pin. The highway light changes from two shadow maps to one at low sun to cover the long shadows of the bluffs. Towns retain the original two maps.

Use `?drive=night` to test the hotel turn-in after dark. The [check](tools/drive_to_hotel.mjs) takes `--night` for this shorter drive. Leave it out for the highway run at normal speed. The [measurements](../../records/runs/california-evening/README.md) distinguish the early trials from the release candidate.

## Regional captions and road loading · 31 December 2026

In the story, `areas_m` in the scene description maps local metres to place names, on foot and in the car. The name, next stop and odometer can all be different. Road service lookahead now respects the direction of the trip as well as that of the map.

The detailed road gets its local files before the game requests full surface textures. A profile still needs those surfaces when it opens. If a crossing fails, drive toward it again after reconnecting. Retry a place that failed to load with R. The [outage comparison](../../records/runs/california-through/blocked-road.json) and [314 handoff assertions](../../records/runs/california-through/crossings-and-materials.txt) cover both routes. The longer browser test in [Playback evidence](README.md#playback-evidence) uses the actual game's clock. Run that separately from the fast native simulation.

## A whole day from the bed · 31 December 2026

Use `tests/whole_day.gd` to exercise the real first morning and the arrival on foot. It shares the measured driving loop with `tests/coast_run.gd`. In the full trip, town time and slow stops run at 4× and cruising on Highway 1 at 1×. The pull-in sequence lets the last driving step finish before starting service. Trip checks passed 69 assertions and the parking test passed 25. [Full run](../../records/runs/california-through/door-to-door.txt).

## The coast in section · 31 December 2026

Atum World cdf9ef07 is landed. [How to bake the local terrain](sources/through/README.md#local-relief-and-through-lanes). The first west Malibu view was 13.6 km before the actual Mugu cut. The new start, `?drive=mugu`, is on the two-lane approach. Do not count a leg switch as a driven distance. Keep a metre-by-metre check for both directions, the separate browser run and an unbroken coast run.

Twenty local patches coexist with the old broad terrain. The 17 mapped lane runs provide evidence only where the two-way count is stable. Local width, vehicle mix, shoulders, omitted turning lanes, bridge shape, planting and business fronts remain estimates. The sections on either side of the detailed 17-stretch Big Sur road still trade resolution for travel distance.

## Latest private drive · 31 December 2026

Start in the guest room or in the car on the California Incline. The corrected profile smoothed the registered Malibu survey, and assisted starts leave room before a fork. The two regional packs now load when the southern road is selected. [The release note](../../records/runs/california-through/README.md) records the per-metre drive, clearance, lighting, offline archive and browser runs. The final aggregate native and repository checks are still in progress.

## Coast starts and covered ground · 31 December 2026

An updated private browser build includes the Incline start, the corrected Malibu drive, walkable pier, real parking layout and per-section USGS colour. The single assisted drive reported 730.213 km and 206 visits. The current engine pin is on the default branch. [Rebuild and test notes](sources/through/README.md), [actual views and measurements](../../records/runs/california-through/README.md). Fresh recordings, the new marker and lamp pass and the latest combined checks remain to verify.

## Malibu Pier and the through route · 31 December 2026

Driving assist now reaches the hotel from the southern road in a single accelerated run. Automatic stops look for a shoulder along the planned route. The next iteration adds [the pier](sources/through/malibu_landing/README.md), 15 palms, the local height and shoreline survey, and the corrected road registration. Native pier checks and a MacBook Chrome visit passed. The shops are scenery. See [current evidence and outstanding tests](../../records/runs/california-through/README.md).

## California by road · 31 December 2026

Use [the through drive](README.md#the-through-drive). The combined engine pin includes the surveyed road profiles, linked lane maps and isolated rear-view glass. The southern and northern approaches and final city streets stream beside the detailed surveys. Both full and reduced map transitions ran on the M2 Air. [Current evidence](../../records/runs/california-through/README.md).

**29 December 2026.** The car crossed the Willow Creek and Gorda join both ways with 27 cars in the northbound run. A saved trip reopens in Gorda on its own when parked beyond the 1,200 m preload radius. The test now looks for a lane inside that stretch and confirms its distance from the join. Gorda’s survey origin is close enough to request Willow Creek, so the old fixture also loaded the neighbour.

- **29 December 2026.** The [southern drive](../../docs/coast-south.md) now reaches Gorda. Check all 17 road sections with the profile tool and the last three with `tests/south_coast.gd`. The Gorda archive contains 329 files. The map, houses, roadside and swell arrive separately.

**29 December 2026.** The combined browser recording added 119 programs across four Chrome runs. The 130,188-byte compressed list covers 898 programs. Story checks passed 52/52 twice and road checks 28/28 twice, at 1× and 2×. See [the recording and its limits](docs/story-slice.md). The MacBook measurement is outstanding.

- **29 December 2026.** The sign follows real turns. Use I for tips, 7 for a photograph, Shift + 6 for the film camera and P for the road journal. Walk upstairs at Bush Street after collecting the key. See [Next stop](../../docs/next-stop.md) for the story tests. The shared pin includes Atum's typed WebGL input fix.

- **29 December 2026.** The same two Atum players now carry food, sit down to eat, and use the window and sill. See [the controls and capture procedure](../../docs/hands.md) and run the hands, servings and trip tests. Recheck the court planting when rebuilding the street survey.

- **First visit, 29 December 2026.** The story shares Atum World’s bounded shader scheduling and safe early planting. Headless deferral passed 48 checks. Use the browser runner on a copy of the saved trip. Refresh the shader recording after the interaction and directions work, then repeat the first-visit timing on the target device.

- **Highway 1, 29 December 2026.** Atum World `1bc370a6` on main. Run `tests/roadside.gd` on the installed road, `tests/road_finishes.gd` on either length, and `tests/verge.py` on Bixby. The full fifteen-stretch export builds with restored packs and the local sheets. The smaller web manifest can identify its fallback even when the authoring list includes Plaskett.

- **Approach to Bubuey's, 29 December 2026.** New homes through 3,410 m. `tests/parked.py` recreates and repairs both obstructions. The two-way run cleared 129,220 walls. All 109,968 roadside walls matched in both directions and no lane became narrower. Atum World `d956605c` is on main.

- **Road pack coverage, 29 December 2026.** The story can be tested on the three stretches in Git and on the restored coast. The save test keeps Point Sur available during its missing-pack case. A native retry reaches McWay when installed. An absent road and manifest take the offline path before loading a second landscape.

- **Trip review, 28 December 2026.** The headless story passed 131 checks including a night at the hotel and reload. Keep the engine and story fixes together. After pinning Atum World `65780b4c`, try returning to Bubuey's from the highway in the exported page.

- **Hotel review, 28 December 2026.** The headless story passed 126 checks including an offline reload followed by two presses of N. The browser keeps the save until restore succeeds. Recheck the exported page after pinning the engine's remote stretch retry fix.

- **Works, 26 December 2026:** Highway 1 from Rocky Creek past Point Sur, Andrew Molera State Park, Big Sur, Nepenthe, below Partington Ridge past McWay Falls, Esalen, Big Creek, Lucia, Limekiln, Kirk Creek and Pacific Valley to Plaskett, fifteen stretches, some 75 km, driven without a stop. Surveyed ground at 2 m, Bixby Creek Bridge and Rocky Creek
  Bridge of 1932, the bridges over the Little Sur River (1953), the Big Sur River (1940), Pfeiffer Canyon (2017), Castro Canyon (1937), Torre Canyon (1955), Anderson Canyon (1961), Burns Creek (1999), Buck Creek (1965), Hot Springs Creek (1963), Lime Creek (1975) and Dolan Creek (1961), Big Creek Bridge of 1938, those over Vicente Creek (1964), Limekiln Creek (1957), Kirk Creek (1975), Mill Creek (1934), Wild Cattle Creek (1975) and Prewitt Creek (1948), Pitkins Curve Bridge (2013) and the rock shed at Rain Rocks (2014), McWay Falls, the sea, 746,000 trees on their own ground and the scrub where a laser saw them, hills for at least 8 km beyond all of it, the Model Y, five other makes in the traffic, 15
  parked cars and six visitors at Bixby Creek, and sound. All but the first were made by tools alone, except that a look from above gave Point Sur's rock ground of its own (`more` in `sources/road/onward.json`). [60 views](docs/views.webp).
- **The rock shed at Rain Rocks** is a road below a roof of stone, open to the sea between pillars. Its roof, every step of both end walls and the bridge before it are off two laser surveys to about 0.1 m, its length, breadth and spans are its builder's own, its stones are laid one by one in the colours of photographs. The lamps inside, if it has any, are not there.
- **Paul's Slide** closed the highway for a year and a half until June 2024. The road was built anew 20 m further into the hill, and no survey has seen that yet. Its line is the map's, its height that of the old road beside it, and the slope above it is as steep as makes it end where the photograph of 2024 shows the rock end.
- **Regent's Slide** has the ground from before it came down in February 2024, in the colours of the photograph after it. The road goes through, as it does again since January 2026.
- **Hills beyond the hills:** the one sheet of far hills had ended below McWay Falls, and further south one looked over the edge of the world wherever no near hill stood in the way. There are three sheets now, and the next one takes over while one drives.
- **Ground on the outer side of bends:** at six lines between stretches the fine ground had ended 32 to 96 m from the road. It goes on for some 600 m now.
- **Redwoods as they stand there:** 128 of them that stand free, over 30 m high, were taken apart in the laser's points: half are higher than 48 m, the crown begins at a third of the height and is 9 m wide near the top and 16 in the middle. The tall ones along the road are built to that.
- **Big Creek Bridge** of 1938 has two whole arches between two halves that hang in the air. Its deck, railings, piers and the backs of its ribs are the laser's of 2016. What lies below them follows the drawing that its engineer H. E. Kuphal published in May 1939: laid over the survey, the two are 0.3 m apart at most and the ribs fit within 0.08 m. The walls that closed its piers later and the openings of the railing were judged from photographs.
- **Bare rock bears no trees.** The sheet of how high plants stand took the tips of crags for wood, on every stretch: some 38,000 points of 2 m are rock now, most of them on the first three stretches.
- **Tracks are of dry gravel.** Their scan is published without its roughness, so they had shone like wet brick, and it is of a red road. They have the pale colour now that 32,000 points along them have on the aerial photographs, much the same on all ten stretches.
- **McWay Falls** falls 24 m from its rock onto the beach, where a laser survey of 2016 with 20 points to the square metre has its edge and its foot. The park says 80 feet. How broad it is, half a metre above and one below, was measured on a photograph from in front. How much water there is nobody measures: 50 litres a second make it as dense as on that photograph.
  It falls as fast as water does, is as loud as that much water has power by two published measurements, and is not heard on the road.
- **The swell** turns towards the shore as it gets shallow, breaks along it and goes round rocks. Until now it stood across the coast in stripes, which one saw from above. Its way, height and length are chosen, how it bends follows from the surveyed bed, and on all lines between stretches both sides agree.
- **Houses:** 586 of them stand as measured or as a guess says so. A laser survey saw the roofs of 431, off by 0.2 to 0.6 m in the middle, two were measured by hand in its points, and 153 lie under trees and get a stock house. Walls with boards, sash windows, doors and eaves are
  invented in the manner of the lodges here. They stand on their own slopes: blind towards the hill, down to the ground on the other side. A third of the rooms have a lamp on after dusk.
- **What is round is round:** the three redwood tanks of the gallery beside the road, seven other houses and water tanks. The map draws them as circles, and their heights are the laser's. That the gallery's walls are of redwood staves follows from what it is known for. Where its windows and its door are is not known here.
- **Bridges with a deck of concrete** have one where the map says so: Bixby Creek, Rocky Creek, Little Sur, Torre Canyon, all three at Esalen and Big Creek. How dark it is has been chosen between its scan and an aerial photograph that is too bright to measure by.
- **Three bridges had stood on solid ground,** since the map forgot to say that they lie higher than what is around: Anderson Canyon, the Big Sur River and Dolan Creek. They span their canyons now.
- **Five bridges ended before their bank,** and Highway 1 dived 2 to 5 m there and climbed out again: Buck Creek, Torre Canyon, Pfeiffer Canyon, Anderson Canyon and Hot Springs Creek. The map drew them too short. They go from bank to bank now, and Buck Creek is as long as the national inventory says, 80 m.
- **Bushes and ferns lie along the slopes** and keep out of the lanes.
- **Point Sur's light station** has its real shape out of the points: the sandstone tower with its black lantern and red roof, the keepers' stone house of three storeys, and white board houses under red roofs. The map had the houses on the rock 5 to 7 m beside themselves, and four near Bixby Creek as well. The naval station below is of pale block and stucco, as its nomination to the National Register says.
- **The road lies under its yellow line,** read out of two summers of photographs from Molera on, 2024 and 2022: trees that hide it in one show it in the other. The bridge over the Big Sur River had stood up to 7 m beside its place, and in Nepenthe the road up to 4.8 m.
- **Houses that the map draws in the road** stand beside it, moved as little as that takes: four in Nepenthe, two in Big Sur, three in Molera, two on Partington Ridge. A road there that the map took from an old census and that no photograph shows ran through a house. It is left out. One on North Coast Ridge Road finds no room and stays, and so does the kiosk between the lanes of Pfeiffer Big Sur's entrance, which really stands there.
- **Ground that the photograph shows in deep shadow** has the colour of the nearest ground in the light, from Molera on. It had been nearly black: 6% of the open ground in Big Sur, 3.3% in Nepenthe.
- **The lines between stretches:** both sides know the lane within 0.3 m at all but the first (0.47), and its height within 0.03 m. Nepenthe first met Big Sur with a kink of 1.8 m, since one was traced on one summer and one on two. The car drives itself over them, other cars go along, and one gets over on foot and out of a saved game (`tests/onward.gd`).
- **The floor of the woods:** needles below redwoods and grey leaves below alders, in the colours of two photographs, and ferns in drifts. Ferns are what people have recorded there. Where they stand is a guess. It costs about half a millisecond a frame between the redwoods.
- **A saved game begins where it stopped,** and in Big Sur after 21 s and not 30, at the bridge after 11 and not 14. The next stretch comes while one plays.
- **Checks:** `tests/start.gd` (every key, saves), `tests/crossing.gd` (over the bridge in 34 s, none of the four wheels more than 0.02 m off the road, the railing holds, one gets out on the bridge and walks under it), `tests/onward.gd` (the first lines, the far ones in six parts, the waterfall, how far the hills go, and saved games far down the road).
- **Speed:** `tests/seam_pace.gd` on an M2 with 8 GB at 1280 by 720, half a minute over a line. From Point Sur to Molera: 13.3 ms a frame, 99 of 100 within 24. From Molera into the redwoods of Big Sur: 24 ms with all stops counted, most frames about 19. Standing between the
  redwoods took 38 ms, half of it for shade, and takes 15.6 since the sun's shadow map is 2048 wide and trees are whole up to 24 m. Single stops of 0.2 to 2 s come at another place in each run, never in the game's own scripts, with 4 to 5 GB of the memory swapped out by
  other programs. That they come from the full memory is likely, not proven.
  The houses cost nothing that can be told from this noise: over the line to Big Sur 23.3 and 18.6 ms with them and 20.2 without.
- **Play it in a browser:** on the owner's private link, whose address is not in this repository. `update.sh` there takes this folder's newest state.
- **Engine:** Atum World `main` since its pull request 76. `atum.lock.json` names the commit.

## The story's first place

- **The streets to Berkeley Street as the photograph has them**, 27 December 2026: five streets traced, ground coloured from NAIP, in one draw call a section. [How and from what](sources/streets/sm/README.md). Needs an engine with `streets/sheet.gd` (Atum World, branch `feat/guest-room`).
  1,028 houses stand there with the roofs that the laser saw and walls in the manner of the place, on heights from the same laser: `game/data/story/sm_houses`, mounted by `sm_streets.gd`. `tests/streets_views.gd` takes pictures, `tests/streets_drive.gd` measures the drive in a browser.

- **Trees, hedges and front gardens on that way**, 28 December 2026: 928 street trees where the city counted them, with the crowns that the laser saw, 1,531 more in gardens, 245 shrubs, 948 low bushes, 76 hedges and 117 garden walls (`game/data/story/sm_plants`, [how](sources/streets/sm/README.md)).
  Needs an engine with `planting/hedges.gd note()` and `rehearse()` (Atum World, branch `feat/guest-room`): with the pinned one the place does not open. It also mends the plants round the guest room, which were drawn as their pictures from afar however near one stood.
- **Poles, wires, lamps, signals, signs, parked cars and the bridge of the I-10 on that way**, 28 December 2026 (`game/data/story/sm_street`, [what is measured, inferred and invented](sources/streets/sm/README.md)). Trunks, hedges, posts, cars and garden walls are hard. `tests/streets_solid.gd` drives there and back among them, touches none, and then drives into five of each.
  Needs an engine with `kerbside/street.gd`, `display/rehearsal.gd` and `streets/signal_cycle.gd` (Atum World, branch `feat/guest-room`): with the pinned one the place does not open. Still missing: lamps hidden under crowns, the gates of the railway crossing, lowered kerbs, traffic.
- **The first 300 m from the room are whole**, 28 December 2026: 66 houses under their own measured roofs, with fronts, gardens, drives and beds, from Dewey Street along 23rd Street. [What is measured, inferred and invented](sources/streets/sm/README.md#houses-and-gardens-whole), [pictures beside the photographs](docs/sunset_park.webp). The way on to Bubuey's keeps its plain houses for now. Needs the engine's `architecture/homes.gd` (Atum World `263da1d8`, branch `feat/guest-room`).
  Cost, in Chrome at 1280 by 720 on an M2 Mac mini without threads, the first 700 m at 25 miles an hour: half of all frames within 16.7 ms, 99 of 100 within 18.6. The longest took 20, 23 and 34 ms in three drives after the list of shaders had been recorded anew, and 85 in the one with the old list, at 430 m. **Record the story's list anew.** Up to 624 draws and 1.5 million triangles, 66 MB of pictures and 54 of meshes; by `footprint` tab 506 MB (655 at its highest), graphics 607 (616).
  Before, the same page over the whole way to breakfast had up to 619 draws, tab 503 and graphics 592. Download 2.8 MB more, packed with zlib. **Not measured:** this inside the whole story, a MacBook Air, Safari.
- **From Berkeley Street down the California Incline to the Pacific Coast Highway**, 28 December 2026: six more kilometres of the same town, continuously drivable from Bubuey's, also with G. [What is measured, inferred and invented](sources/streets/sm/README.md#from-berkeley-street-down-to-the-sea), [pictures beside the photograph](docs/to_the_sea.webp).
  The Incline on its shelf with its arch rail, the bluff out of the laser, Palisades Park with its palms, Santa Monica Bay with the mountains and the pier. As before the fires of January 2025. `on_the_way` in `game/data/journey.json` names what travels as parcels, 15.5 MB before compression, and `tools/story_web.py` reads it. Two new checkpoints, `incline` and `pch`.
  Needs an engine with `streets/bank.gd`, `display/bits.gd` and `display/glb_meshes.gd` (Atum World, branch `feat/guest-room`): with the pinned one the place does not open.
- **What the way to the sea costs**, in Chrome at 1280 by 720 on an M2 Mac mini, without threads, all 6 km in one go at 58 miles an hour with the page's own list of shaders, 28 December 2026: 13,846 frames, half within 16.7 ms, 99 of 100 within 18.6. The longest was 19, 33 and 38 ms in three drives, where the last had only one over 33, at 519 m. Up to 537 draws and 1.8 million triangles, 58 MB of pictures, 44 to 50 of meshes.
  By `footprint` the tab holds 504 MB at the end (612 at its highest, while the page opens) and graphics 561 (594); the drive before it, 500 and 513. On the way to breakfast, the same page and speed: longest frame 31 ms, up to 619 draws, tab 503 (591) and graphics 592 (602). Without the list of shaders three frames take 134 to 152 ms, at 519, 3,157 and 3,359 m, and none with it: **the list of the story has to be recorded anew.**
  Stretches are built 4 ms a frame when somebody is 430 m from them, and leave at 700 m with their parcels.
  `tests/streets_drive.gd` had dressed the streets twice until this day, so **its earlier numbers below are too high**. With that mended and the building spread out, the way to the sea went from 844 draws at the most to 537, the tab from 580 MB to 500 and the longest frame from 862 ms to under 40. **Not yet measured:** a MacBook Air, Safari, the whole story on this drive.
- **The way on along the coast to Malibu Pier** is looked up and not built: [route and what has to be fetched](sources/streets/sm_coast/README.md). The owner may still say that the coast is to be shown after the fires.
- **What the way cost with the trees, before the poles and cars**, in Chrome at 1280 by 720 on an M2 Mac mini, without threads, at 40 miles an hour, 28 December 2026: half of all frames within 16.7 ms, 99 of 100 within 18.7. On the last drive over the whole way the longest frame took 67 ms, one of 8 over 33. On earlier drives of the same day most pages had one frame of 95 to 207 ms, at another place each time. Found since: a hedge that was made whole in one frame.
  Up to 1.08 million triangles and 706 draws, 60 MB of pictures and 35 of meshes. By `footprint`, on the same 600 m: tab 406 MB and graphics 548 with plants, 386 and 441 without, so 127 MB more; the graphics process alone differs by 70 between runs. Download with Brotli 8.6 MB more.
- **What the streets cost before the trees**, in Chrome at 1280 by 720 on an M2 Mac mini, exported without threads, 28 December 2026: 620 m of 23rd Street at 40 miles an hour, 83 sections about, one frame every 16.7 ms as the screen asks for, the longest 19 ms. 150 to 490 draws, up to 0.87 million triangles, 41 MB of pictures and
  28 MB of meshes. Before the first picture 0.55 s. Download with Brotli 11.2 MB: town 9.6, houses 1.4, cracks 0.2. The room's block, the car and people were not in that page. **Not yet measured:** the whole story on this drive, a MacBook Air, Safari.

- **The room on Dewey Street and the bend before it** stand in their own light, 27 December 2026: `game/story/places/sm_dewey.tscn` in place of the block shell, and `sm_dewey_block.gd` in place of the model street.
  [What is measured, inferred and invented](sources/venues/sm_dewey/README.md). `tests/story.gd` walks through the room, `tests/dewey_views.gd` takes fixed views of all of it, also from the driver's seat.
- **To do where the story is put together:** `shell` in `game/data/venues/sm_dewey.json`; the block added at the same place with `north`, `set_hour`, `lit_by`, `attach_to`, `carry` and `stand` as its first lines say; `data/story/sm_dewey/*,data/story/sm_dewey/plants/*` and the far copies of the two parked cars in the include filter of
  `tools/story_web.py`; and in the browser's copy the engine's main with `display/simple_files.gd`, or sky, car and leaves are too dark and blue there.
- **What Dewey Street costs**, on an M2 Mac mini at 1280 by 720, 27 December 2026. In the browser's renderer, run on the desktop: 100 to 298 draws, 0.46 to 1.51 million triangles, 163 MB of pictures and 35 MB of meshes with the Model Y and its cabin, 3.3 to 6.6 ms a frame, 8.1 at the wheel.
  In Forward+: the same draws, 219 to 242 MB of pictures, 28 to 48 MB of meshes, 8.3 to 9.5 ms at a screen of 120 pictures a second. Download with Brotli, without the engine and the Model Y: room 11.8, street 7.3, plants 3.2, parked cars 0.7, together 23.0 MB.
  A real export of the place with the car, without threads, in Chrome 1280 by 720 on that machine: 3.7 to 7.1 ms a frame; at the density of a Retina screen, 2250 by 1266, 6.8 to 9.2 ms and 14.2 at the wheel (a full MacBook Air has half as many points again), 237 MB of pictures, no error of a shader. The first look at the room waits 1.6 s and the first at the wheel as long, while shaders are made: show both behind the curtain.
  **Not yet measured:** the MacBook Air itself, Safari, and the place inside the whole story.

## Next

1. The road goes on: past Plaskett and some 85 more to Malibu, where the older native build of Wanderlust waits. Each takes a few minutes of machine time and a look.
2. The game data of those after Point Sur lie in a store outside Git ([README](README.md#a-road-of-stretches)), some 50 to 90 MB each. All of the road would be some 5 to 7 GB.
3. Birds that one also sees.

## Known to be wrong or missing

- The sea stands at its mean level all day. The tide there runs from 0.04 to 1.67 m. The air is a stand-in: AERONET has the real one.
- The six visitors are small dark figures of a few pixels on the photograph, and could be boulders. Who they are, where they look and what they do is chosen: `sources/people.json` says so. They stay where they are, and nobody speaks to you.
- The parked cars stand and lie as photographed, light or dark. Their makes, and which end is the nose, are chosen: `sources/parked.json` says so. 26 cars drive, about as many as the photograph has, without the queue at the roadworks of that day.
- The strip of asphalt beside the lane in the turn-outs is drawn as gravel.
- Which kind of plant stands where is a guess from height, tone and distance to the sea. Missing though often reported here: Pride of Madeira (the purple spikes beside the bridge), blueblossom, monkeyflower, Monterey pine.
- Rocky Creek Bridge: the arch, its columns and the towers are where the laser saw them. The widths of its ribs, the piers at both ends and the ledges on the towers are judged from one photograph and the span.
- The bank at the north end of Rocky Creek Bridge rises beside the road like a block: the ground keeps the steps of its grid.
- The birds are heard and not seen. Their voices are recorded in central California, which of them lives here leans on sightings within 6 km, how loud and how often they sing is chosen. Nobody has listened to the mix: it was judged by levels and spectrograms.
- Waves are 1.6 m high all day, for the eye and the ear, and a breaker that one hears is not one that one sees. Their loudness follows a line of ours through published spectra, with the distance to the break assumed, and above 1.5 m it is guessed from lower ones.
- The bridge over the Little Sur River: year, spans, length and widths are the inventory's, place and height the laser's. Which span is the long one, the depth of the beams, the columns and the pattern of the railing are reckoned, not seen.
- The national inventory knows some more viaducts of 1986 along the slope that the map does not mark as bridges. They are drawn as road on the ground.
- Under cypresses the ground has the colour of the open ground around: no photograph of what lies there was at hand.
- Nobody stands and nothing is parked south of Bixby Creek yet: that takes marks on a photograph.
- The track from the houses at Big Creek down to its beach stops at the bridge: it would run below Highway 1, and a stretch has one ground there.
- South of Plaskett, before Gorda, the road ends for now, and only the hills go on.
- The far hills around Plaskett have a strip of sea fog on the coast 20 km further south, as the satellite saw it that day. The next sheet should take another day.
- The openings of the rock shed are as its builder's drawing and photographs have them, and what its roof rests on inside is reckoned. Gravel lies on the roof; how thick it is nobody says.
- Esalen has its houses and tanks as measured. Its hot baths on the cliff, the pool, the garden and the lawns are not made: the ground there has the colours of the photograph, and that is all.
- The viaduct of 1981 at Sycamore Draw, 18 m along the slope, is drawn as road on the ground.
- The tunnel to Partington Cove is not there: the path ends before it. Nor is the one below Highway 1 to the look-out over McWay Falls.
- The rock beside McWay Falls is dry and bare, where it is wet and green in truth. No spray drifts from it, and the sea does not reach its foot at high water.
- The terrace and the palms of the house that once stood above the falls are not there.
- Little Sur and Point Sur are still built with one summer and with their shadows. Their yellow line lies open, and five houses beside Point Sur's service roads reach into those.
- Below the redwoods there are ferns alone. In truth sorrel grows there as a carpet, and bracken, tanoak and bay between the stems, and fallen trunks lie about.
- Nobody looked at each house: which wall has a window, what it is made of and its paint are chosen by dice from `sources/houses.json`. There are no porches, stairs, terraces, chimneys or signs, and a house built in steps down a slope stands on a high foot. What one bumps into is still the outline of the map.
- Seven houses at Point Sur's naval station lie some 2 m beside where the laser saw them, and five more elsewhere up to 3.5 m.
- The lantern of Point Sur is square where the real one is round, has no gallery and does not flash.
