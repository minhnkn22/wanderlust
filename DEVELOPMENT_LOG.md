# Wanderlust development log

## All 17 stops playable & King City Supercharger hub · 2 January 2027

Activated all 9 remaining dormant stops in `places/bixby/game/data/journey.json` so every stop from Santa Monica to San Francisco is playable on foot and by car (including `G` autopilot and `?drive=` direct starts). All 3D architectural/natural scenes and two-pass Chrome visual reviews were produced by Claude Opus 5.6 ([checks](records/runs/california-all-attractions/README.md)).

- **Reusable attraction system (`story/places/attraction.gd` & `story/places/coastal_attractions.gd`):** one authoritative JSON per stop (`data/story/attractions/*.json`) drives walkable decks (with sloped ramps), solid collision boxes, named walking spots (`near_spot`), venue anchors (`order`, `checkin`, `bedside`, `bay`, `yard`), seating (`hands.sit` + short `rested`), interactive docent NPCs (`talked nora` / `talked lee`), Atum `Fixture` charging posts, warm evening lights, photo zones, and automatic procedural road-tree clearing (`_clear_foliage()` filtering `part.scene.growth._cells` and calling `road._foliage.forget()`). Mounts identically on `ProfileRoad` (`south`, `north`, `central`), detailed `Road` (`big_sur`), and standalone `Town` (`king_city`).
- **Nine newly playable attractions:**
  1. **Malibu Pier (`south_004`):** Malibu Pier Coffee Bar kiosk, ocean-view benches, and west-side beach access ramp to the surf (`malibu_water`, `malibu_pier`, `south/malibu_pier`).
  2. **Santa Barbara (`south_038`):** Stearns Wharf timber promenade, Spanish-revival café pavilion, market-umbrella harbour tables (`south/sb_stearns`).
  3. **Pismo Beach (`south_083`):** bleached-cedar dune boardwalk, octagonal surf overlook, dune fencing, surfboard rack, benches (`pismo_surf`).
  4. **Piedras Blancas (`south_109`):** split-rail boardwalk overlook, interpretive wildlife shelter, 26 sculpted northern elephant seals, docent Nora (`piedras_lookout`, `talked nora`).
  5. **Ragged Point (`south_114`):** Big Sur Gateway arch, wind-bent cypress bluff trail, Ragged Point Inn cliffside lodge check-in & overnight sleep (`ragged_bluff`, `south/ragged_lodge`).
  6. **Gorda (`big_sur/gorda` + `central_000`):** Gorda Springs General Store, redwood picnic deck, King City turnoff signpost (`gorda_overlook`, `big_sur/gorda_store`).
  7. **King City Supercharger (`scene: "king_city"`):** dedicated Salinas Valley hub scene reusing the compact drivable town layout with warm Salinas Valley materials (`king_city_looks.gd`), 8 glowing Atum `charging_post` stalls under a solar canopy, Salinas Valley Diner & patio (`king_city/diner`), connected via a non-intrusive detour from Gorda and northbound return onto Big Sur toward McWay Falls.
  8. **Point Lobos (`north_004`):** 8 gnarled Monterey cypresses, granite outcrops, cedar trailhead platform, naturalist Lee (`point_lobos_trail`, `talked lee`).
  9. **Santa Cruz (`north_026`):** West Cliff promenade, benches, Mark Abbott Memorial Lighthouse / Surfing Museum with glowing dusk beacon (`west_cliff`).
- **Two visual faults caught by Opus in Chrome and fixed before GO:** procedural road trees growing through Point Lobos and Santa Cruz (fixed cleanly via `Attraction._clear_foliage()`), and dark WebGL2 headlight shadow-map striping at King City and Bush Street at night (fixed by disabling shadows on the wide 68° low-beam cone in `gl_compatibility` mode in `story.gd`). Both are candidates for Atum World upstream extraction (`profile_land.gd` exclusion rects and `lights.gd` Compatibility shadow handling).

Lesson: procedural road vegetation (`profile_land.gd` / `profile_verge.gd`) must respect landmark exclusion rectangles with crown margins, and wide low-beam `SpotLight3D` cones in WebGL2 Compatibility produce severe shadow-map striping unless shadowed off or heavily biased.

## Seventh and eighth rounds of the engine · 2 January 2027

Updated California to Atum World `b35a4242` ([#157](https://github.com/anka-ventures-labs/atum-world/pull/157), [#158](https://github.com/anka-ventures-labs/atum-world/pull/158)). Released on the private link as `v-a20965e82c39` ([checks](records/runs/california-eighth-round/README.md)).

- **Browser save protection:** `interface/keep.gd` mirrors saves and prints synchronously to `localStorage` with deletion tombstones, and `pack.mjs` serializes `GodotFS.sync()` via `window.atumSyncFS`. Tested live in Chrome by wiping IndexedDB `/userfs` while preserving `localStorage`; reloading recovered the saved trip on `south_000` with no chooser.
- **Shaders & speed:** refreshed `tools/story_programs.json.xz` (`1,636 -> 2,079` programs) for the updated front, lawn, sward, laid and beach shaders (`0` missed on ordinary start). Dewey Street frame times tightened to `p50 16.7 ms / p95 16.7 ms / max 16.8 ms`.
- **Known pre-existing defect found during Opus visual review:** `lawn.gdshaderinc` no longer declares the `reads`/`weedy`/`uneven`/`heights`/`level` uniforms passed by `turf.gd` (lost in `760e382e`, already present in `v-162d4fd6d029`), leaving Santa Monica's modelled lawn blades buried at `y=0`. Reported upstream to Atum World.

## Sixth round of the engine · 2 January 2027

Moved California onto Atum World's sixth round (`2dd1484d`, landed at `9ee30b25`), one system at a time, keeping ours wherever theirs was worse or heavier. Released on the private link as `v-162d4fd6d029` ([checks](records/runs/california-sixth-round/README.md)).

- **Now shared with Atum World:** `+`/`-` cruise control (`streets/driver.gd`), progressive bay pull-in and approach (`streets/parking.gd`, dropping `story/approach.gd`), roadside charger lookahead (`streets/wayside.gd`), legacy save import (`Keep.import_legacy()`), room acoustics and venue sound (`audio/acoustics.gd`, `audio/place_sound.gd`), and road-to-road corridor crossing (`onward/corridor.gd`).
- **Seven engine faults fixed upstream** in [Atum World #155](https://github.com/anka-ventures-labs/atum-world/pull/155) and [#156](https://github.com/anka-ventures-labs/atum-world/pull/156): fast cars stranded past an exit circle, car windows ignored once rooms were registered, walls subtracted twice from outdoor sound, streaming web builds misclassified as Sample mode (skipping wall low-pass filters — found by measuring spectral tilt in Chrome), cruise continuing after autopilot arrival, houses built in one frame despite stepped loading, and scene shells unable to mark overhead doorway blockers.
- **Kept local:** the Dewey Street and hotel shells (matched by eye), single-scene streaming lookahead (phone browser memory budget), v1-to-v2 save upgrades, and moving-origin road cues.

Lesson: Godot's `audio/general/default_playback_type.web` setting numbers Stream as `0` and Sample as `1`, whereas `AudioServer.PLAYBACK_TYPE_STREAM` is `1`. Always verify web DSP filters by measuring actual audio output in Chrome, not just headless bus checks.

## What the playtest left over · 2 January 2027

Three faults were named at the last release and left for later. The owner asked for all of them. Released on the private link as `v-9bd7832e079c`.

- **The camera stays under the door.** It went through the wall over the café's door as one walked in. Places now tell the camera what hangs above a head, in the café and in the house on Dewey Street. The engine's half is in Atum World ([#152](https://github.com/anka-ventures-labs/atum-world/pull/152)).
- **One outfit** of the owner's own build was cut anew. It is private, as its wearer is.
- **The café's card in the guide shows the café**, from above. It had a cup of coffee from somewhere else.
- **R** no longer sets the car on a side road that only ends. The road to Fort Point is no longer asked for before its list is there, which filled the browser's log with errors. The list of shaders to make ahead was recorded again.

Lesson: what stops feet and what stops the eye are two lists. Whoever draws a door has to fill both.

## The road goes on · 2 January 2027

The owner drove north with G, and the road ended before Malibu: bare ground, no message. Every file of the road was there. The computer that serves the page had stopped doing so, and the next stretch never came.

- **Ahead of time.** The page now fetches the next 80 km or so while nothing else travels, and keeps them. A line that goes for an hour is not noticed. It needed one change in Atum World ([#151](https://github.com/anka-ventures-labs/atum-world/pull/151)): `later.keep_ahead()` and `road.files_ahead()`.
- **Said, for as long as it lasts.** Whoever gets to the end all the same reads why, and the car goes on by itself when the road comes. The old words stood there for two seconds and then nothing did.
- **No jumping ahead.** N and its hints are gone. The drive is the game. Stops can still be chosen from the list.
- **The writing** again, all of it: what to do next, what the host says, the journal, the guide. Nobody is mentioned whom the player has not met.
- **No picture of the engine at the start.** The game begins on its own dark ground and wears the compass. Godot's licence stays in the credits.
- **Small things from the same playtest.** F to get out is shown where there is something to get out for. The house's front door has to be opened. The café's sign has the arched letters of the one it nods to. The Screen tab is on the left, the guide's on the right, and the guide shows its pictures in the list of stops too. The time of day stands in the lower right corner of the map. The first two travellers in the owner's build are the ones that were asked for.

- **Two holes in the road that only a drive of the whole coast showed.** The autopilot still had the old jump: G, pressed while the next stretch was coming, went past 40 km of Big Sur. It waits now. And the circle in which one scene hands over to the next could be missed by a fast car on a slow picture, which then stood before bare ground for good. It crosses from anywhere behind the circle now.
- **The beginning again.** The greeting fits between the map and the guide, and the film shows the café's sign as it is (`tools/film.py --only`).

Lesson: a page that is served from a desk needs something that starts the server again, and a game that streams has to be tried with the line cut. `tests/road_ahead.gd` covers the list; the cut itself was tried in Chrome.

## Take your time · 2 January 2027

The owner played the worn road and asked for a slower beginning and a game that looks after itself. Released on the private link as `v-5902b766769a`:

- **The beginning.** A film made out of the game itself (`tools/film.gd`, `tools/film.py`) plays over the loading page: what this trip is, the highway, the places. Then one chooses who travels, their colours and a name (`game/story/traveller.gd`, `web/traveller.js`). The name is used by the host and at the hotel. Every word a player reads stands in `sources/words/words.json`, written by Gemini Neon and checked by `tools/words.py`.
- **The house on Dewey Street.** The bedroom's door opens into a shared area with kitchen and living room, where the host works at a standing desk. A corridor leads to the street and the car is parked at the kerb. The bedroom and its door are as they were: a first version had moved the door, and the owner saw it at once. [What is measured and what is invented](places/bixby/sources/venues/sm_dewey/README.md).
- **G plays the whole trip**: walks, orders, sits, eats, drives, parks at views, takes the pictures, stops for a restroom and checks in (`game/story/pilot.gd`). Any movement gives the controls back.
- **Driving.** Plus and minus hold a cruising speed up to 155 mph. The small map shows the way to the tracked stop. Arrowheads on the ground show the way on foot, or back to the car (`game/story/wayside.gd`). The plate reads FRANK until somebody changes it.
- **The screen in the car** (`web/`): trip, music, films from YouTube in a frame that floats, four games and a guide to 69 real places with pictures.
- **Breakfast** follows the café's published menu.
- **The first streets.** Dewey Street and the café's block were drawn again after the real ones: a brown, planted hillside with its wall and fence, the tank in its open frame, an old patched road, rails, signs and parked cars, the nearest houses, ivy, the long studio and cracked asphalt. About 11 MB more to download. `tests/town_views.gd` takes the same pictures before and after.
- **Better people, for the owner's own build.** Pictured, synthetic performers can take the host's place, the traveller's (four women, four men) and that of five people at Bubuey's, and one receives at the hotel. They blink, look up and speak. Their packs are private and lie outside this repository, in the folder of `WANDERLUST_CAST`. Without it everybody is as before. A check in GitHub Actions keeps them out ([CAST.md](places/bixby/CAST.md)). The drawing is Atum World's new `people/performer.gd`. Whoever travels with the face of a guest does not meet themselves: that guest stays as before.

Lesson from the autopilot: at Bixby the view lies across the other lane. The nearest lane there leads on for miles before it can turn, so the car drove past. It parks on its own side now. For a restroom it walks along the shoulder where a cliff leaves no room beside the car. `take_time view bixby` and `take_time restroom` check both, coming over the bridge from the south. At Fort Point the only bay lay outside the stop, and then the car went round the loop and away: without a bay it stops in its own lane now, where that comes nearest (`take_time view fort-point`).

An independent review found ten faults, none of them large, and each is mended. The ones a player would have met: following a later stop marked everything before it as skipped for good (earlier stops now stay open), a walk with G could set out for a car several kilometres away, and the film's loading figure stood still when the download failed. `take_time follow` covers the first two.

Lesson from taking Atum World's newer engine: `ride.restore()` opens the car again when a save names its folder. The plate, the dash and the picture in the window hung on the old car and went with it. The story leaves the folder out when it restores, and `take_time controls` looks at all three afterwards.

The same engine drew nobody else on the highway: a ride that begins without models never told its fleet about the traffic, and that fleet was dressed later. All checks were green, because Godot goes on after a script error. Look for `SCRIPT ERROR` in the log of a test that passes. It is mended in Atum World, and `take_time view bixby` waits for somebody to pass.

The first page with that engine stopped after nine seconds, with every test without a picture green. Hedges asked for a picture whose pack the page had put away already ([Atum World #147](https://github.com/anka-ventures-labs/atum-world/pull/147)). The dark under cars did not compile there either, and two of the page's scripts were not copied. Play a new engine in a browser before anything else is built on it.

In the browser the autopilot then stood in the door of the hotel room for good. The window is marked outside its glass, where nobody can stand, so the search for a way took in the whole house, and among walls one place takes longer to look at than a frame allows. Fast machines without a picture got through it. The goal is now a spot in the room in front of the window, whoever waits for a way gets more of the frame, and an autopilot that cannot finish says so and hands over. `take_time room` counts the places looked at, and is in the suite now.

The last run in the browser had 60 mph set by hand. At the hotel the autopilot let go of the wheel, as it does on arrival, and the speed that was set drove the car on past the door and onto the sidewalk. A set speed is now held only for a hand on the wheel. `take_time room` and both `take_time view` arrive with 60 mph set. And when YouTube's player gives up in the middle of a film (its error 5), the film goes on from that second.

The list of shaders that the page prepares was recorded again: 1,502 programs, from the town on foot and by car, every stop by day and at dusk, and the hotel, at both pixel densities. The old list lacked 237 of the 239 that the new town needs. `story_browser_check.mjs --mode tour` goes through the stops and `story_record.sh` starts it.

Lessons from the people: a static list of callables in a script crashes Godot at exit on Linux, so the queue of `story/cast.gd` is a node. Shade baked for a neck has to come from below all of the skin, or the lowest of it stays dark. And a skin colour is reckoned from the skin somebody has, or a dark face turns to chalk.

Lesson from the film: pictures taken outside the page need the shaders that the page has. `display/simple_files.gd` over a copy of the game gives them.

## A road that has been driven on · 1 January 2027

The owner found the road flat and asked whether the Hanoi build has relief maps. Both have them. Ours was equally dull everywhere and nobody had driven on it. [Atum World #143](https://github.com/anka-ventures-labs/atum-world/pull/143) now wears asphalt by rule, varies a town from a list of styles and draws distant land coarser. This place sets how worn, which styles where, and from what distance. [Pictures and timings](records/runs/california-worn-road/README.md).

`depth_prepass` is off in the browser. Godot leaves that pass out for chips that draw by tiles, going by the maker's name, and a browser gives "WebKit" for every maker. The page's own fix for holding the pack twice gave way to the engine's shared one, `own.mjs`.

An independent review of the engine change found a land piece that could go missing for good after a jump, several centre lines on a road of four lanes, and wear that began anew in each section. All were reproduced by a test before they were mended.

Lesson: patched test pages skipped `display/simple_files.gd`, which converts shaders for the browser. Colours came out dark, and we first corrected the palette and not the page. When a colour looks wrong in only one build, compare that build's files with a released one before touching the data.

## Looking at every kilometre · 1 January 2027

The first normal-speed drive in the browser took a picture every kilometre. Two faults that had passed every automatic check were plain to see. The road around Vandenberg crossed white desert, because both colour sources have a hole there, one white and one black. Steep lots in Malibu carried slabs of up to ten floors, because each box was drawn from its roof to its lowest corner.

The [converter](places/bixby/sources/through/README.md#ground-that-the-current-maps-leave-blank) now completes both colour layers from USDA's flight of May 2012, clears plain white over the sea and [steps houses down a slope](places/bixby/sources/through/README.md#houses-on-a-slope). `verify.py` rejects land without colour, and `tests/hillside.py` checks that terraces cover their lot exactly. The 2014 flight and later ones were tried first and are blank over the base. Rebuilding with the old code reproduced every installed packet, so the difference could be limited to ground colour, cover and buildings. Both steps stay in the local converter for the reasons in [the Atum notes](docs/atum-world.md).

The observer can start and stop part way and outlasts a full disk. [Checks, pictures and the three-part drive](records/runs/california-open-coast/README.md). Lesson: a picture per kilometre belongs in every release of the road, before the long list of assertions.

## A pyramid in the sea · 1 January 2027

The second normal-speed drive showed a grey pyramid in the water by San Simeon. It was a broken cell in the old height atlas, and so was a mound beside the road at Rincon. Checking every suspicious cell against USGS found six such places. [`readings.py`](places/bixby/sources/through/README.md#broken-readings-in-the-height-grids) replaces 73 cells from a written record and keeps the build offline. One more mismatch turned out to be a mine and was left alone. Lesson: look up the real height before smoothing a spike, because Morro Rock looks the same to a filter.

## Rest at the charger · 1 January 2027

Two trials changed the energy threshold for looking for a bed. Both stopped near Santa Cruz during sunset. The new itinerary keeps the original fatigue rules and offers a break at the existing Pismo charging turnout. A completed automatic charge is the only event that can start the eight-second choice. G cancels the break and retains the full charge. If the player stays, the existing Atum World car-rest rules advance the clock and adjust needs once. No extra real-time wait of 90 minutes and no change to the sun, road speed, starting time or save format.

Both choices passed in the [Pismo browser test and a Point Sur fixture](records/runs/california-golden-hour/README.md#when-to-take-a-break). The [two continuous simulations](records/runs/california-golden-hour/light-on-the-road.txt) reached Bixby in the last light and finished in San Francisco. The whole-day fixture now checks the solar elevation at the approach. The installer’s last blocks and walk to the upstairs window passed in Chrome.

[The release checks](records/runs/california-golden-hour/README.md#release-checks) passed 202 browser assertions, a save upgrade and every native crossing. One group of three long Big Sur crossings kept running out of time on a busy laptop, as it had on each earlier release. The runner now gives each of the fourteen crossings its own case under the same 150-second limit. The build is on the private link.

## A clear view through the crossings · 1 January 2027

A series of ten photographs on the last 425 metres showed the guide coming back as the car entered Bush Street. The story had treated the loading curtain at a normal map boundary like a selected jump. It now preserves U through the final frame of that transition. A failed crossing, a jump, a title or an empty battery still restores the guide. The shared curtain has no California rules.

The new regression failed on the previous build on the first drive out of Santa Monica. The revised build passed 359 checks across the twelve transitions in both directions, plus 40 separate HUD checks. Both display densities kept the view clear through the Incline and restored the guide after a deliberate jump. [Before and after, build sizes, comparison results and native rechecks](records/runs/california-evening/README.md#keeping-the-view-clear-into-san-francisco).

The browser observer can start in the guest room, walk out, eat breakfast, drive and walk upstairs at the end using the same keys available to a player. It measures its heading from a short step after leaving the car. It navigates to the existing venue anchors without assigning a position. The [morning](records/runs/california-evening/breakfast.json) and [night](records/runs/california-evening/hotel-stairs.json) checks cover the two walks in isolation. The observer records additional frames near mapped viewpoints because a short landmark can pass between kilometre marks.

The [full native day](records/runs/california-evening/final-journey.txt) completed in free roam. The browser passed 202 checks across six runs and reopened a save from the previous playtest at the same station. The native trip also showed a missed opportunity. The scheduled rest at Santa Cruz can coincide with sunset. Check the day’s rest needs against the existing places to stop before setting the final itinerary.

## Connecting the far shore and the final blocks · 31 December 2026

The disappearing northern approach at Fort Point was a model alignment problem. Fitting the carriageways into the tower frame placed the landing about 66 m west of the extended straight. The new bridge reaches the upper road bench and nine supporting structures reach the installed hills. See the [Marin reconstruction](places/bixby/sources/stretches/sf_gate/README.md#marin-approach--31-december-2026) for which dimensions come from observations and which were inferred. The player continues through the Presidio.

The first change to bluff shadows moved the line across the road. Measuring six settings over 17 stations led to a single foreground map for the low sun on the highway. In the [final comparison](records/runs/california-evening/README.md#checking-the-final-renderer) the revised beam and city lighting still had occasional long frames. The shared bridge compiler, lighting and traffic changes landed in [Atum World](docs/atum-world.md). California owns the shadow setting, landmark, window density, weather and new night departure.

The revised offline archive matched the test build. Comparing the engine scripts and shaders and the changed game inputs to the Air caught no mismatches. Both the 1× and 2× browser runs passed the Point Mugu test and the forward and return crossings passed natively. Preserve the existing saves and verify the remaining story and road cases before switching the private link.

## A playable comparison at Point Mugu · 31 December 2026

The private browser playtest and the separate offline game now contain the same controller, labels and world packets from `991b642b`. The earlier browser page stays available for existing sessions. A save on the most changed deck in Malibu reopened at exactly the former survey station, drove on and stopped. The two new starts on the installed package and the private web address each crossed the cut. The observer braked, changed camera and got out.

The [fixed cameras](records/runs/california-through/README.md#the-point-mugu-drive) show the earlier four-lane slope and the two-lane cut in the revised ground. The median moving frame interval on the M2 Air stayed at 16.7 ms, but the 95th percentile rose from 16.8 to about 33 ms. Both comparisons ran on a shared machine. Keep the measurements with the images and distinguish steady motion from a cold arrival.

The final native run reached 38 passes before separately exercising three timed-out rows under their original deadlines. The [final count](records/runs/california-through/release-native.txt) is 41. The browser tests at 1× and 2× reached 98 passes apiece after one repeat of the 2× Incline run. The 206 registered ground images and all other streamed files were checked again in the local package.

## Getting the road before its surfaces · 31 December 2026

The cold browser check blocked every file of the first detailed stretch. It took 20.283 seconds to tell the driver on one run, outside the 20-second limit. In the instrumented reproduction, the first blocked request came **11.949 seconds** into the change of scene. The browser had already requested 37 asphalt, rock and other surface textures. The 8-second allowance for a failed connection had barely started.

The game now asks the existing Atum Road for the destination files before downloading that texture set. The new candidate has its planting and geographic data when it opens. When its files are ready, the game adds the scanned shaders to the candidate's material list so they follow the same moving origin as the road. ProfileRoad builds the deck during loading and still receives its surfaces up front. A failure leaves the old map and the traveller in place. The closed curtain names the road during a long wait. The player can drive forward to retry a crossing or repeat N for a shortcut.

The [repeated outage](records/runs/california-through/blocked-road.json) requested zero road textures. The same limits apply. On the M2 Air both browser densities then passed the blocked transfer, retry, driving and saved-trip checks. The [two-way crossings](records/runs/california-through/crossings-and-materials.txt) check every road and bridge shader exactly once on the detailed roads. This change orders the existing shared loader around this game's two types of road and its scan manifest. A second game with an equivalent split would justify a shared helper for the late material registration.

The region title follows the current survey station in both directions. When the driver turns back, the service search also looks the other way. The region data supplies the captions and intervals. The first walk in the browser now waits for the actual car interaction range before turning around and pressing F once. The whole-day test lets the car stop itself at the café. In a separate [audio shutdown reproduction](records/runs/california-through/cafe-and-mixer.txt), fixed simulation frames outran the mixer. The three long road fixtures now leave the main loop alive briefly **after** freeing the game. This interval adds no game time.

## From the guest room to the hotel window · 31 December 2026

Testing the whole day, starting at the bed, exposed two problems that the shorter starts could miss. The local clock consumed almost seven hours by the Pacific. The approach now uses four in-game seconds for each second of travel. Open-road cruising above 8 m/s stays at real time. Gauge drain and caffeine rates were rescaled with the local clock to preserve their amount per in-game hour. The same 200 in-game seconds still cross the low-food threshold. The test now checks the quiet period, crossing and duplicate suppression separately.

At Pismo the car issued the stop signal inside its last moving step. Starting a charge at that moment let the trip count the final centimetres as driving away. A controlled pass from 16 percent battery returned with 15.4 percent. It now leaves the same test stretch with 99.7 percent. Service starts once after that step reaches the odometer. One reset path covers refusal, takeover, a failed stop and departure. This ordering lives in the story because it joins the traffic controller to this game's trip and services. A second game using the same combination would warrant promoting the coordinator. Atum World's rule that driving away disconnects a car is intact.

[The complete accelerated drive](records/runs/california-through/door-to-door.txt) started in the room at 8:06, passed the coast at about 9:26, parked and charged at Pismo, passed Bixby in late afternoon, rested near Santa Cruz and reached the hotel after dark. The same guest paid for breakfast, sat outside, ate and drank, then drove to the hotel. The driver walked to check-in, climbed the stairs and opened the last view. The run recorded 738.908 km in the vehicle and 106.28 m of walking, 206 road and town section visits, 11 percent battery left, zero rescue charges and free roam. Its route is longer than the 730.211 km direct Incline test, which starts after the first town legs. Neither is a claim about road atlas distance.

The browser build uses a fresh web export of the revised controller. A control export of the preceding script matched the original compiled resource byte for byte. Checked all 1,058 bootstrap hashes again, then verified the 11,113 streamed resources. The controller and trip settings changed together. Streamed art and the save format stayed the same. [The two Pismo runs and control checks](records/runs/california-through/pismo.txt) show the effect of the ordering change. Use the additional full-day test before judging the lighting schedule or service stops from a shortcut.

## A road cut above the Pacific · 31 December 2026

The first west Malibu test used a camera several kilometres before Mugu. Reprojected the original roadbook station, took a fixed camera at the correct cut and compared both maps. A test grid on the MacBook confirmed that the browser already received and projected the right photograph. The slope and summit were missing from the mesh. A first attempt to vary the material brought out artificial rows. The closer survey in the Atum World terrain compiler now supplies the same real shape to rendering, walking and vehicles. Reused the available scans, camera, traffic, weather, sky, parked vehicles and recording bank.

A bare-earth image alone made dips over five streams. Retained their separate ground and fitted approach grades across the mapped abutments. At Point Mugu the upper surface is roughly 65.4 m above local water, the road 17 m. The contact checks exercise both directions. An earlier comparison found that adding an elevation surface without fitting the lane could bury the shoulders. Rebuilding them together kept the open Pacific in view. The broad grade correction on eastern Malibu removes an artificial climb of up to 23.6 m. The visual costs and locations are recorded in the [through-drive log](records/runs/california-through/README.md).

Atum World #138 merged after its hosted test passed. The independent review flagged sample precedence across a join and a reading reaching the wrong arm of a hairpin. The follow-up adds a four-part join fixture, an origin and range check, and two real ground-reader tests. The Air read the wet and dry meshes, with 9,805 ground checks and 7,915 drive checks. The engine suite also needed the tracked Git file list in its isolated copy. A broken launcher pointed to a missing Blender application. The two optional vehicle authoring tests for Blender were skipped. No Godot window is required on the Mini.

Rebuilt the browser content from the same Godot 4.7.2 export. Seven of the 1,058 bootstrap resources changed, all data. Verified every decoded stream against the previous export or the compiled survey. Optional `--game-audio` captures only the browser game's final mix. Test the clip byte length before accepting it. A codec pair includes a comma and split the previous data URL in the wrong place.

## Cross Creek, Gorda and the offline edition · 31 December 2026

During the final survey sweep, station recovery failed the 23 cm tolerance on the southern profile. The change of direction at a local registration knot had reached 51 degrees between samples. Fit the route after applying the browser survey offsets, keep the original local-map coordinates for lookup and resolve existing WGS84 crops back to the new plane. The maximum adjacent chord turn on the new southern line is about six degrees. The two-metre Malibu data, markings, lot, crown projections and the other connections were rebuilt. All 1,427,630 one-metre placements passed on the Air.

A separate cold Gorda start exposed a routing issue at the end of a through lane. Reserve stopping distance after selecting the intended lane, so a service spur cannot win by the amount of the setback. Both road recording passes now drive more than the 15 m required. New tests visit the registered Malibu mark and the deck with the camera, take a foot path from a free space to the gate and back, and retry the Gorda start before crossing each chapter in both directions. The pier and lot are delivered in separate southern packs. See [browser recording, archive and controls](places/bixby/README.md#making-a-local-playtest-copy).

The reusable reader, surface overlay, route-constrained stops and opportunistic texture request are on the Atum World main branch. The player package uses the existing server. Its first extraction exposed a missing publish module import, corrected before the release candidate was tested. The MacBook ran the engine and browser. The Mini assembled and served static files only. The principal remaining gates are the combined game test run, cross-family checkpoint review, exact-head CI and owner playtesting.

## A connected journey with measured ground · 31 December 2026

The southern route uses a selection of the original Malibu tree assets. Candidate roots come from the 2023 lidar register. Atum rejects unusable ground, building contacts, paving and road surfaces. The existing lot and parking models supply the pier's 86 stalls, 27 vehicles, lamps and kerbs. We now preserve the full occupied footprints of parked vehicles. The pier and parking lot load together through a single section signal. The placement test and test cameras use the same registration as the road. The approach still has estimated signs and shop fronts. The buildings on the pier have no interiors.

The air and the road now have separate coordinates for changing sunlight along the route and baked light at the hotel. A missing town plan or local lane file keeps the occupied scene. On a withheld neighbour, the car stops with its front or rear axle supported. The pending assisted drive resumes after loading unless the player cancelled it, braked, steered or left. The old test had left an arm on the window sill and never advanced the action that opens the door. The real handover now runs in the order fixture, which passed 201 checks. An earlier suite run also found the hotel clock, return-to-Malibu and partial-install assumptions. Rerun them before sign-off.

Atum World 78a14976 is on main via #137. The country tests caught a dependency cycle. Moving the reader into landscape kept its original street API, and the rerun passed. The first independent review found no blocking issues, and the priority regression confirmed the need for a one-attempt, low-priority queue for optional colour. The final drive fixture passed 7,915 checks. The per-section photographs respect local origins, fall back to vertex colours and share the existing ground sampler.

The first full Incline run passed, with an overnight rest after Santa Cruz and arrival in daylight. The updated private preview was opened at five starts in Chrome on a MacBook Air. This validates the route and the installed online presentation. It does not certify frame rates on other computers. Further work is shader coverage, the new roadside and night lights and final verification. [Test notes](records/runs/california-through/README.md).

## A pier and the first complete drive · 31 December 2026

Automatic service stops now look for shoulders on the current route and respect the distance required to use a service on foot. A 4.5 km reproduction at Big Sur Valley had left the car inside a campground loop, where the route to the next chapter failed. Atum World's optional `on_route` filter also checks the lane and station at the end of the merge. Engine candidate e0377048 includes that and opt-in wear on the streamed lane surface. The game reuses the NOAA pavement strip at its measured scale, ten passing cars, a gravel and grass edge, twelve fictional service turnouts and 36 unbranded posts. Tight bends now take 2 m samples. Keep the native games on the MacBook.

In the first continuous run the car reached Bush Street on one charge stop without a rescue. See [the run](records/runs/california-through/README.md). The corrected Malibu registration followed. The old local projection differs from the statewide one. Applied the original browser's station offsets before lookup, took the tighter bare earth, imagery and tidal edge from the local inset and excised five duplicate buildings before mesh generation. The original browser pier is baked with one set of contacts. Its first native test caught a null-parent check. After fixing it, 1,016 checks and a Chrome visit passed.

Chrome previously kept the names of released facade scans across map changes. The lightweight road now skips those downloads and the detailed road retains the four compressed pairs until retirement. The mixed browser run's texture errors went to zero. Its timed character-switch assertion failed, so the test now waits for the actual streamed character. The native suite also exposed the town clock using camera latitude after reload and an obsolete expectation of no Malibu return. Fort Point also deliberately tries a missing street plan and a partial local highway installation. The loader now declines both before asking the engine to parse a missing file. These changes await the next full run.

## The through drive · 31 December 2026

From the California Incline one can drive north through Malibu, Pismo, Big Sur and Monterey, visit Fort Point and drive through the Presidio to Bush Street. The two long approaches use 182 streamed road sections from the previous California survey. Four more cover San Francisco. A smaller install has a substitute for missing central terrain. [Sources and limitations](places/bixby/sources/through/README.md) explain where the measurements end. The sun follows the car's latitude. On the open road the clock now follows elapsed time so a full drive does not consume more than a day. The near-shore light, clouds, haze, panel fades, journal, return route and directions share the same story.

The original Gorda archive was missing. Rebuilt it from the public survey, restored Willow Creek and removed the old Plaskett pack's overlap with the tracked swell and houses. All 28 store entries checked locally. Both replacement archives restored into a fresh folder. Upstream camera work is in Atum World #136. Keep testing on the MacBook. The first route checks and limitations are in [the run record](records/runs/california-through/README.md).

## Joining the coast · 31 December 2026

The California through-drive branch starts from the Willow Creek and Gorda survey (00b7adc1). Pin Atum World 5ab18f9d for the profile road, terrain, lane links, frontages, moving sea and clock. The long approaches can use the same Ride, Town, driver, road streaming and footing as the detailed stretches. Keep the existing Big Sur survey intact. The game owns California map registration, appearance and the connections between maps. No second driving controller or renderer is needed.

The existing story with sixteen installed stretches passed 53 Chrome checks before the pin change, including save and hotel. An integration trial on the new pin loaded a measured profile each side of Big Sur, accepted steering through the road driver and reached 17 m/s on the southern approach. Its first clear morning and low-sun views expose sparse shoulders and an abrupt start to the northern road. The pin passed engine.py and landed. Integrated crossings, rerecording and final visual review are outstanding. Keep subsequent Godot and browser verification on the MacBook while the mini is in use.

**29 December 2026.** The car crossed the Willow Creek and Gorda join both ways with 27 cars in the northbound run. A saved trip reopens in Gorda on its own when parked beyond the 1,200 m preload radius. The test now looks for a lane inside that stretch and confirms its distance from the join. Gorda’s survey origin is close enough to request Willow Creek, so the old fixture also loaded the neighbour.

## 29 December 2026 · Gorda and Willow Creek

Extended the detailed road south with two measured sections. Atum World now fits variable stretch lengths and grades large roads in bounded batches. Gorda uses USGS ground and photography, a laser check on the building outlines and one deck across the line to Willow Creek. The registered colour transition, reconstruction and rights are in the [recipe](places/bixby/sources/stretches/gorda/rebuild/GORDA.md). Recomputed the swell from the entire road, including the new boundary at Plaskett.

The profile check passed all 17 sections. The [southern test](places/bixby/tests/south_coast.gd) passed 170 checks including 6,386 car poses. Earlier drives across Plaskett and Willow Creek passed with traffic in both directions. The private store rejected a new upload. The Gorda archive is separately verified against the manifest.

**29 December 2026.** The combined browser recording added 119 programs across four Chrome runs. The 130,188-byte compressed list covers 898 programs. Story checks passed 52/52 twice and road checks 28/28 twice, at 1× and 2×. See [the recording and its limits](docs/story-slice.md). The MacBook measurement is outstanding.

## The turn, the journal and the last window · 29 December 2026

The sign, driver and trip now use the same road search. The passenger can put an arm out of the window, eat and drink at the table, and keep a picture of the sea. Ellis asks for the photograph of McWay Falls. Upstairs a guest can find the print. The room key leaves the last view to find. The hotel card waits for the shutter and offers free roam.

The line, directions, shutter, print store and typed WebGL state restoration are in Atum World. California retains the itinerary, writing, meal and camera interactions, and which picture goes over the bed. The foundation pin includes [#115](https://github.com/anka-ventures-labs/atum-world/pull/115) and [#116](https://github.com/anka-ventures-labs/atum-world/pull/116). Chromium with Mesa replayed 764 recorded draws with zero errors or skips after 45 errors before the change.

Godot 4.7.2 ran 256 in-order, saved and skipped-stop checks and 23 checks of detours and earlier saves. A separate final-room test reproduced the browser driver's attempt to stand outside the window on the ground floor. The driver now approaches the glass from inside the room. Six checks include the key, room, window, photograph, end card and passage back to the door after sleeping. A focused Chromium trip into the hotel earned its single stamp and opened the end card with no invalid WebGL draws. These CPU-only checks use on-demand rendering. They do not measure the Air's frame rate.

## Local road journal · 29 December 2026

Atum World gains `interface/shutter.gd` for clean frames and `interface/prints.gd` for bounded local albums. These reuse Godot's viewport readback, JPEG encoder and Atum's checksummed `Keep`. The older `photo.gd` sends the player a file. The journal keeps its own pages beside the trip. The guide, controls, stop captions, clock and stamp stay in the story. Each album holds 32 pictures up to 960 × 540 and 96 KiB each before metadata and backups. It reads one slot at a time. The game decodes only the displayed page. Taking a picture reads the full frame and compresses on the main thread.

Add `Album.new()` after the HUD and stop line are ready, then call `setup(self)`. For 7 call `album.take(here)` with the nearby stop IDs before `journey.take_photo(here)` and proceed only if accepted. The stop signal turns a simultaneous shutter press into one stamped picture. P calls `toggle()` and Shift 6 calls `toggle_film()`. The journal handles its own navigation. A stop can provide a `caption` string. Repeated visits keep the first stamped photograph. A skipped or restored stop never creates a picture of an unrelated view. Headless tests still record a logical photo action.

From `places/bixby`, run `"$GODOT" --headless --path game --script ../tests/album.gd`. On a display use `"$GODOT" --path game --script ../tests/album.gd -- FOLDER --proof` with an existing temporary folder to see the empty book, finder, stamped and loose pages. Replace `--proof` with `--dark` and add `--disable-render-loop` before `--script` for the stopped-renderer check. The fixture uses a drawn horizon with known colours and a solid magenta HUD. The two saved views must decode to identical pixels with sky above sea.

The isolated fixture passed headless, with an actual stopped renderer, and with native GL at 1280 × 720 and 640 × 360. The first two full-resolution test files used 13,764 and 13,680 bytes. A 320 × 180 WebGL export using the story project name in Chromium wrote the stamped and loose files in IndexedDB, 3,640 and 3,636 bytes. Both pictures survived reload. Turning a page left the trip paused and Esc resumed play. These results use invented test artwork. They do not measure a full town. Forward+ also passed at 640 × 360 using Mesa Lavapipe 25.0.7 through Vulkan 1.4.305. The initial Chromium Vulkan driver fell back to GL because it lacked the Xlib surface extension. Integrated story checks belong with the pin and controls.

## Turn signs in town · 29 December 2026

The route, decision at a junction and road distance go into Atum World in `streets/directions.gd`. The game keeps the stop names, choice of parking bay, miles and feet and when to show the arrow. It uses the existing sign, icons and lane network. A separate navigation graph would lose the driver's lane and vehicle restrictions.

In `places/bixby`, `"$GODOT" --headless --path game --script ../tests/directions.gd` checked 683 places on the 3,409.1 m to the café and 1,059 on the 5,285.7 m from there to the Incline. Every five metres and at both ends the distance fell as it should. Both routes matched the driver. The check counts five turns and seven respectively. Follow Stewart Street through its bend. The short unnamed link from Berkeley to Olympic is part of one right turn.

The same test restores the pins in both directions and misses a turn on purpose by driving across Ocean Park Boulevard. The next search waits a second. The check on the story scene, 32 m before 23rd Street, reads “100 ft · 23rd Street”. To take that picture run `"$GODOT" --path game --script ../tests/directions.gd -- --turn-shot /tmp/turn.png`. Tests here ran headless with a candidate engine and the stop line. The rendered picture and pin are part of integration.

## A table in the court · 29 December 2026

The first sip counts when the lid reaches the lips. Changing seats, carrying the cup to the car or reopening the save keeps the remaining portions. [Hands](docs/hands.md) records where the gestures, poses and picnic furniture come from. A pass over the town planting clears trees that grew through the court. Three guests occupy their own places and 29 remain available.

The combined Godot tests passed 22 window and exit checks, 20 ordering and portion checks, and 63 trip checks. Atum World passed its 81 trip checks and the gesture fixtures with both fitted bodies. Inspected native camera frames for both travellers, including the cup in its holder, a bite, a sip and the left arm at the window. A sleeve can still clip the door cap at full steering lock. The browser check now also operates the table, cup, window and sill with real key events.

## Returning to a street at dusk · 29 December 2026

Adopted [Atum World #113](https://github.com/anka-ventures-labs/atum-world/pull/113) after #121. The browser now prioritises the saved scene and hour, can draw a progress curtain and can defer optional pipelines. A restored evening street uncovered a wait on a missing planting worker. The engine now handles this case in every place. The deferral suite passed 48 checks. Linux software graphics confirmed browser save and restore but give no reliable Mac startup measurement. See the conditions and outstanding measurements in [the story notes](docs/story-slice.md).

## Arriving on Highway 1 · 29 December 2026

The approach to Bubuey's now connects to the restored fifteen-stretch road. The package list retains growth made separately from the larger terrain packs. All 28 roadside checks passed. Five drives into the rails stopped at five rails. A regeneration test checks that later road edits keep the colour samples and take new ones only when the underlying photograph is available.

A three-stretch browser test restored the same position on the Pacific Coast Highway, then requested a southern stretch omitted from that export. Deliberate travel can use the fallback if the manifest positively identifies the shorter road. The same test excludes listed downloads that fail, unknown names and reloading a save. Large and small exports share that logic.

## Measured homes through Berkeley Street · 29 December 2026

The last 850 m to Bubuey's now use the survey, the mobile home court, the motorway bridge, new frontages, and the corrected Lincoln crossing. The build places 75 of the 107 measured homes, including 36 mobile homes. Building footprints and heights come from the survey. Doors, façades and paint use local rules. See [the street review](docs/story-slice.md#from-the-motorway-bridge-to-bubueys-2560-to-3410-m--29-december-2026).

The clearance test reproduced two overlong parked cars encroaching on five lanes or turns. Shorter cars clear both sites, with a 20 cm adjustment on the shore. Both directions and the 5,576 lane checks pass, including all 45 tight cases. The last five desktop views show the road through the housing and workshops. Browser timing on Apple hardware is still outstanding.

Atum World [#111](https://github.com/anka-ventures-labs/atum-world/pull/111) supplies the obstruction query, the common home rules and the bridge improvements. Wanderlust owns the measured locations. The engine passed on GitHub and `engine.py landed` verified the candidate on main.

## Restore a trip with or without the optional road packs · 29 December 2026

The three-stretch checkout passed 58 save checks. With all 15 packs installed, the same test mistook a successful restore at Plaskett for a lost save and expected a return to the falls to end at Point Sur. The story test made the same assumption on retry. The missing-pack case now registers a known stretch without installing it, while keeping the fallback available. A retry and a reload must reach McWay if it is installed.

A trip whose road directory and download manifest are both missing returns to the current scene before preparing a second landscape. The first full run showed that classifying an offline road as a missing entry disabled retry. Only a stretch removed from the catalogue may use that path during async restore. A known stretch stays on N with the original coordinates, progress and wallet, and the opening town cannot autosave over it. The 53 trip and 31 traveller-break checks passed on the full checkout before this change.

The availability policy and route-specific fixtures stay in Wanderlust. A second place with the same manifest and fallback rules would justify a shared helper in Atum World.

## Checkpoint · 29 December 2026

At the owner's word everything was brought to a stop, committed and pushed: [the handoff](docs/handoff-2026-12-29.md). Six lanes rest as `wip` on their own branches in both repositories: houses to Bubuey's, highway, first visit, next stop, hands, coast. Only the houses to 2,560 m are in main. The scripts that lay on one disk are in `records/workshop`, two old drafts of the plan in `refs/archive/t3`, three packs of the new coast in the store on Drive. The sweep of every 90 minutes is paused. Nothing new was built for this entry, so the checks are those of the entry below.

## Houses from 2,140 to 2,560 m · 29 December 2026

`feat/the-town-6`: Opus's sixth stretch (`e3c4dce6`, Atum World `0f46f286`, unchanged). 63 houses, shops and flats, 433 altogether; 2.4 MB to fetch, at most 31 draws more. A strip of pavement in our lane at 2,250 m, a finger of it in the turn at 848 m, six crossings painted twice and 33 boards standing alone are gone.

Put right: Bubuey's is at 3,410 m, not at 2,560. The notes of the stretch before said that 420 m were left. After this one 850 m are, with about 60 plain houses and bare halls; stretch 7.

The browser check played from another Mac reads what the page noted itself, for a slow line made it fail. Folders of the engine vanished twice, both clean and merged; all our worktrees are locked now (`git worktree lock`).
## Proposal 1 + Proposal 2 (cold pipeline pre-warm, daytime indicator gating, & bidirectional occasion cleanup, `feat/programs-and-screens`) · 29 December 2026

Implemented and verified Proposal 1 (Atum World `6a2a1692`..`fa603752`, Wanderlust `008ce892`..`622ce11e`) and Proposal 2 (`2a` `98ddea11`, `2b` `2815105a` / Atum World `0dfa00a6`, `2c` `b9a9f205`) on top of `origin/main` (`#117`, `bde6f15d` / Atum World `011223d3`), recorded updated `places/bixby/tools/story_programs.json.xz` (`779` programs, `123,828` bytes, `1,006` pipelines across `14` FBOs / `40` VAOs / `33` states; `dpr=1`: `547` programs total, `early 175`, `drive 101` [was `196`], `town 51`, `bubueys 114` [was `143`], `big_sur 48` [was `80`], `sf 46`, `sf_bush 73`, `evening 83` [`48` excl]), and verified in Chrome on the M2 mini (`dpr=1`, `0` errors):

- **Proposal 1 (`ahead.js`, `shell.html`, `ahead.gd`, `curtain.gd`, `story.gd`, `tests/page.mjs`)**:
  - Records compact `pipelines` (`fbos`, `vaos`, `states`, `byProgram`) during `--record` and pre-warms ANGLE/Metal `MTLRenderPipelineState`s via 0-pixel `scissor(0,0,0,0)` degenerate draws with full GL state save/restore (including active texture + per-unit sampler bindings and UBO slot 0; unit-tested in `tests/page.mjs` with strict full-state snapshot equality and bad-FBO/MSAA/VAO quiet-skip + `getError() === 0` assertions).
  - Boot budget capped at `4000 ms` after `early` links; warm boot batches up to `96` cached pipelines without unnecessary `fenceSync` round-trips (`+0.39 s` warm vs published `#117`: `4.13 → 4.52 s`; `early` `335` pipelines warmed at boot); open-play throttling (`LATER = 2`, `80 ms` cadence, skipping ticks when `rAF > 22 ms`); `curtain.show_progress(...)` shown when curtain wait exceeds `2 s`; `ahead.prefer(scene)` prepares reloaded place first (`--mode road` reload at Bixby prepared exact `443/443 = 335 early + 108 big_sur` pipelines).
  - Split Santa Monica into `drive` (`<= 350 m`) and `town` (`> 350 m`, requested in background once seated or `> 80 m`).
- **Proposal 2 (`2a`, `2b`, `2c`)**:
  - **2a (`sf_golden_gate.gd`)**: keeps `emission_enabled = true` on `_bulb` and `_lit` and toggles `emission_energy_multiplier` (`0.0` vs `3.0`/`1.25`). Audited all `vertex_color_use_as_albedo` sites — every one carries non-white vertex colors, so none were touched. Zero `grounding.gd`/`surface.gdshaderinc` or wear/detail/normal/roughness/triplanar changes.
  - **2b (Atum World `lights.gd`/`car.gd`, `story.gd`, `story_browser_check.mjs`)**: optional `glow_day := true` default (switched via `"glow_day": false` in Wanderlust) gates car turn-signal `OmniLight3D`s to `night > 0.05` while indicator lamps blink identically; dusk/night additive shaders stay in `"evening"` prepared in background below `10°` sun elevation (recorded via `--record`-only `20:30` passes in `story` and `road`).
  - **2c (`story.gd`)**: bidirectional `ahead.over()` drops unclaimed departed-place programs on both forward (`SM → Hwy 1 → SF → Bush`) and return (`→ SM → Hwy 1`) trips (`0` errors, `265` programs deleted across the round trip; claimed Godot `BaseMaterial3D`/`gdshader` programs are left intact to preserve Godot's cached `WebGLUniformLocation`s).
- **Chrome `dpr=1` before vs after (`0` errors on all after runs; `com.apple.metal` untouched, `1,066.7 → 1,158.7 MiB` across 2 `--cold` runs)**:
  - **Warm (`#117` `before_warm_117` → `after_warm2`)**: `ready 4.13 → 4.52 s` (`+0.39 s`); `room_forecourt` `6 → 2` over `100 ms` (worst `583 → 567 ms`); Dewey `40–258 m` worst `100 → 17 ms` (`17 ms` flat across all 4 buckets!); Incline `17 ms` flat; `opened again at highway` `9.7 → 8.5 s`; `Bush` curtain `800 → 717 ms`, post-curtain `17 ms`; footprint **`2,006 → 1,964 MB` (`-42 MB`)**; `aheadBefore.missed = 0`.
  - **Cold #1 & #2 (`c_cold1`/`c_cold2` → `after_cold1`/`after_cold2`)**: **FAIL (`Opening cards closed` ate `Enter`) → 43/43 PASS (`0` errors)** on both runs; `ready` `13.41 / 11.47 s → 13.54 / 14.80 s` (`+0.13` to `+3.33 s`, within `+5 s`); `MTLCompilerService` in `room_forecourt` **`31.14 / 31.20 s → 4.67 / 5.72 s` (`-83%`)**, in `dewey_drive` **`2.11 / 2.34 s → 0.21 / 0.24 s` (`-90%`)**; `room_forecourt` worst **`1,117 / 1,400 ms → 550 / 583 ms`**; **Dewey `40–44 m` worst `1,267 / 1,433 ms` (`2 > 100 ms`) → `50 / 67 ms` (`0 > 100 ms`, `p95 = 16.8 ms`)**; Dewey `88–267 m` & Incline `29–602 m` **`17 ms` flat (`0 > 100 ms`)**; `Bush` post-curtain **`17 ms` flat** (curtain `2.43–2.50 s` warming SF Bush pipelines behind curtain); footprint **`1,989 / 1,985 → 1,960 / 1,952 MB` (`-29 to -33 MB`)**.
  - **Pixel equality (`#117` vs `Proposal 1+2` static views)**: `bush-bay/lobby/stairs/door/fire` `mean 0.22–0.73, p99 1–3, >5% = 0.00%`; `bush-desk/room/street/uphill/downhill/arrive` `p99 1–3, >15% <= 0.08%` (HUD clock digit only); `dewey-view-chase/hood/wide/wheel` `mean 0.15–0.43, p95 1–2`; `cafe-ref12/43/counter` `mean 0.13–0.33, p95 1–2`.
  - **Road (`--mode road`, `dpr=1`)**: **31/31 PASS, `0` errors**, `ready 4.52 s`, `plaskett 1,902 MB (max 16.8 ms)`, `cross_little_sur_to_bixby max 16.8 ms / 0 > 100 ms`, post-reload `bixby 854 + 930 = 1,784 MB` (`pipesAll/Done = 443/443`).
  - **Return trip 2c (`SM → big_sur → sf → sf_bush → SM → big_sur`)**: `0` errors; `1,565 → 1,837 → 2,033 → 2,028 → 2,193 → 2,095 MB`, `885` programs created / `265` deleted across forward & return transitions.

## First-visit Metal pipeline measurement (`--cold`) & shader program audit (`feat/programs-and-screens`) · 29 December 2026

Implemented `--cold` first-visit Metal cache-miss simulation and `MTLCompilerService` CPU tracking in `places/bixby/tools/story_browser_check.mjs` (without touching `com.apple.metal` or changing any game/engine code beyond `--cold`) and completed the Part C ("what is compiled when") and Part B (program/variant) measurements on the published page `~/Wanderlust-native/play-browser/page/story` (`v-e8df29f6392c`, `dpr=1`):

- **`--cold` mechanism & proof (`story_browser_check.mjs`)**: `page.addInitScript` wraps `WebGL2RenderingContext.prototype.createShader`/`shaderSource` before `ahead.js` and `renderer.js` load so `ahead.js` hashes/matches original sources (`aheadBefore.missed = 0`, final `missed = 19` identical to warm; `0` WebGL/shader errors) while salting 100% of rasterized vertex (`455/455`) and non-depth color fragment (`467/467`) shaders with a per-run nonce behind an unreachable `gl_Position.w < -1.0e35` / `gl_FragCoord.w < -1.0e35` guard (zero pixel change, zero `discard`).
  - **Warm** (no `--cold`): `ready 4.79 s`, **`MTLCompilerService` CPU `0.00 s`** (`0` every phase), `room_forecourt` `3` over `100 ms` (worst `600 ms`), `Dewey 40 m` `0` over `100 ms` (worst `67 ms`), `Bush Street` `550 ms` behind curtain, total post-boot `> 100 ms` **`7`**, `gpuFootprint 807 MB`, `43/43 PASS`.
  - **`--cold` #1 (seed `793823`)**: `ready 13.41 s`, **`MTLCompilerService` CPU `113.35 s`** (`boot 41.23`, `room_forecourt 31.14`, `dewey_drive 2.11`, `town_bubueys 17.34`, `sea_incline_reload 0.48`, `hwy1_fort_point 20.45`, `bush_hotel 0.60`), `room_forecourt` `8 > 100 ms` (worst `1,117 ms`, ate rapid `Enter` card skips), `Dewey 40 m` `2 > 100 ms` (`700, 1,267 ms`), `Bush Street` `1,183 ms` behind curtain, total post-boot `> 100 ms` **`15`**, `gpuFootprint 949 MB`.
  - **`--cold` #2 (seed `392110`)**: `ready 11.47 s`, **`MTLCompilerService` CPU `99.39 s`** (`boot 32.55`, `room_forecourt 31.20`, `dewey_drive 2.34`, `town_bubueys 15.71`, `sea_incline_reload 0.55`, `hwy1_fort_point 16.52`, `bush_hotel 0.52`), `room_forecourt` `9 > 100 ms` (worst `1,400 ms`), `Dewey 40 m` `2 > 100 ms` (`1,017, 1,433 ms`), `Dewey 258 m` `1 > 100 ms` (`217 ms`), `Bush Street` `617 ms` behind curtain, total post-boot `> 100 ms` **`18`**, `gpuFootprint 943 MB`.
- **What is compiled when (cold pipeline probe, `seed 106609`, `83.29 s` `MTLCompilerService` CPU)**:
  - `ahead.js` (`gl.linkProgram`) compiles `MTLLibrary` (`~0.15–0.20 s` CPU/program; `~120 ms/program` main-thread stall if `LINK_STATUS` blocks synchronously — `757 ms` `waited` stall in `room_forecourt`, `6,823 ms` `hurried` stall on early jump to `bubueys`), but does **not** compile `MTLRenderPipelineState`.
  - First draws compiled `249` unique `(program, FBO format, VAO layout, blend/depth/cull, mode)` pipelines across `159` unique programs (`1.57×`: `99×1, 43×2, 10×3, 5×4, 2×7`): `112` during boot, `33` new in `room_forecourt` (alongside `132` background `ahead.js` `drive` links burning `26.54 s` CPU), `34` new in `dewey_drive` (`20` already-linked programs; **`0` `aheadLinks`, `0` `godotLinks`, yet `1.57 s` `MTLCompilerService` CPU and a `1,283 ms` GPU-process stall** vs `67 ms` warm), `41` in `bubueys`, `29` behind `bush_curtain` (`bush_post`: `0` new pipelines, `0.00 s` CPU, `17 ms` flat).
- **Part B offline audit (`v-e8df29f6392c`, `542` `dpr=1` programs / `684` total)**: `early 177`, `drive 162` (`102` excl), `bubueys 144` (`99` excl = `~49.5 MB`), `big_sur 73` (`22` excl = `~11 MB`), `sf 40` (`22` excl = `~11 MB`), `sf_bush 63` (`42` excl); leaving Santa Monica leaves `214` exclusive `drive`+`bubueys` programs (`~107 MB` at `0.50 MB/program`). Pass split: `202` base/2D, `229` `MODE_RENDER_DEPTH`, `111` `USE_ADDITIVE_LIGHTING` (`41` in `drive` alone). Pure `StandardMaterial3D` splits (`183` progs across 12 shader bodies): `21` progs split solely by `vertex_color_use_as_albedo`, dynamic `emission_enabled` toggle in `sf_golden_gate.gd:175,178`, `14` `detail_enabled` wear progs in `sm_bubueys.gd:464`, and `33` `normal+rough` variants.
- **No implementation beyond `--cold` yet**: two concrete proposals (pre-warm `early`+`dewey` `MTLRenderPipelineState`s with 0-pixel degenerate draws behind the curtain + split/throttle `ahead.js` background compilation; plus cut `~50–70` accidental shader variants & reclaim departed-place programs) submitted to lead for approval before building.

## Houses from 1,710 to 2,140 m · 29 December 2026

`feat/the-town-5`: Opus's fifth stretch (`1a3bc660`, Atum World `0f46f286`). 83 houses and blocks of flats, 370 altogether; 3.8 MB to fetch, at most 85 draws more; a building with two roof heights stands as two blocks. Squares of the town with fewer than three houses are drawn with their neighbour, in all five stretches.

Checked together: all headless tests of the story, 43 + 31 checks in Chrome without an error, 55 MB before one can play, footprint 1,948 MB after the story and 1,967 on Highway 1, no picture over 50 ms on Dewey Street and two over 100 at the start in the room (worst 550), for a returning visitor on the mini. The list of shaders is that of the stretch before: no new kind of surface.

## A start of 55 MB, and houses, shops and offices to 1,710 m · 28 December 2026

`feat/the-town-4`: Opus's fourth stretch (`7d83419c`, Atum World `a2f44503`, its #108). 22 houses, 287 altogether, since large buildings line this part; 61 shops, offices, halls and flats of the town as one block each on their outline, with fronts by rule and invented names. 0.7 MB to fetch, at most 47 draws more.

With it Neon's `feat/textures-smaller` (`9d4b80b4`, Atum World `b5f59c6c`): houses, people, plants and sounds that nobody needs in the first seconds come after the start, larger pictures are compressed for the graphics card, the memory of the page grows in smaller steps. Astra's review found six faults (a saved traveller overwritten, cars of Bush Street deleted with those of Santa Monica, a cancelled parcel that never came again, invisible obstacles of a part that failed, a missing van, a first sound that was silent); all mended, each with a test that failed first.

Checked together: all headless tests of the story; shaders recorded anew, 728; 43 + 31 checks in Chrome without an error; 55 MB before one can play instead of 70; footprint 1,949 MB after the story and 1,962 on Highway 1; on the way to Bubuey's no picture over 50 ms on Dewey Street, two over 100 at the start in the room (worst 533), for a returning visitor on the mini. On the way one fault of an older batch: a place that was left stood without a tree until the end of the frame while its plants were still being laid; it is freed at once now (`shell.gd`, `tests/pull_in.gd`).

## Codex Astra P1–P2 fixes (`a`–`f`) and `origin/main` (`feat/the-town-3`) merge on `feat/textures-smaller` · 28 December 2026

Fixed all six Codex Astra findings from `e8f56dfe` / `257baa32` (each proved RED first on real objects, real overlapping PCKs, and real `Later` queues in `tests/story_defer.gd` [38 checks] and `tests/story_parcels.py`), merged `origin/main` (`c1ca2c73`, `feat/the-town-3` with `sm_homes_3` and `tools/streets/carry.py` / Atum World `771eb1c1` → pinned `b5f59c6c`), and kept `PROJECT_STATE.md` and `story_programs.json.xz` identical to `origin/main`:

- **P1 a (`story.gd`)**: Saved traveller identity (`pm`) stays preserved in `_saved_who` across `snapshot()` and autosaves while its parcel is unavailable or its rig fails to open, with background retry (`_tend_figure()`) opening `pm` automatically once it arrives; key `8` checks `_be()`'s boolean return, says `"The other traveller has not come yet"` when unavailable or corrupt, and never announces success or overwrites the save on failure.
- **P1 b (`story_web.py`, `sm_streets.gd`, Atum World `streets/lot_cars.gd`)**: Packed `sm_parked.pck` at its own disjoint mount root `res://assets/cars/sm_parked` (zero path overlap with destination `defender_110.pck` / `porsche_930.pck`); added multi-shelf `LotCars.car_dir(shelf, car)` so `sm_streets` and `sm_bubueys` resolve cars across `["res://assets/cars", "res://assets/cars/sm_parked"]` and dropping `sm_parked` never invalidates Bush Street's cars.
- **P1 c (`sm_streets.gd`)**: Moved `sm_parked` request ownership and cancellation from `Part` to `sm_streets` (`_tend_parked()`, `_parked_ready()`, `_fail_parked()`); retreating past `ASKS + 150` from `_olympic` no longer cancels `sm_parked` while `_mid` needs it, and retreating from all non-`""` street parts cancels cleanly and re-queues on return.
- **P1 d (`sm_streets.gd`)**: Added `StagingFooting` proxy delegating `base()`/`floor_height_at()`/`ride()`/`kerb` and buffering `add_posts()`/`add_walls()`/`add_boxes()` until `_put_commit` runs after all part steps (`_put_bank`..`_put_boxes`) succeed, so a failed part (e.g. good street/cars + broken houses) leaves zero invisible solids in `footing` and rebuilding a shut part never duplicates solids.
- **P2 e (`sm_bubueys.gd`, `story.gd`)**: Cached wear textures in `_pictures` by path (`1` texture shared across all `wall.jpg` materials); `story.gd` includes `sm_parked` in `_bubueys_parcels_ready()`/`_bring_bubueys()` on web (without dropping it early), and `sm_bubueys.gd` tracks `_cars_missing` across `car_shelves` so the VW appears as soon as `sm_parked` arrives even if opened beforehand.
- **P2 f (Atum World `audio/bank.gd` & `audio/voices.gd`, `heard.gd`, `story.gd`)**: `Bank.prefetch(..., on_ready)` + `Voices.play()` replay deferred one-shots arriving within `150 ms` (skipping stale `> 150 ms` clips), and `Heard` proactively prefetches car/foot one-shots (`indicator`, `wiper`, doors, steps) via `prefetch_everyday()` and café `till` via `prefetch_cafe()` when Bubuey's or the `cafe` bank is brought.
- **Headless verification**: Atum World `page.mjs`, `circles.py`, `anka_browser.gd`, `sh tests/run.sh country` (`249 s`, `0` skips) and `sh tests/run.sh streets` (`181 s`, `0` skips); Wanderlust `engine.py` (`b5f59c6c`), `story_parcels.py`, `homes_once.py` (`sm_homes`..`sm_homes_3`, 265 houses), `story_defer.gd` (38), `saves.gd` (58), `trip.gd` (53), `traveller.gd`, `start.gd`, `fort_point.gd`, `sf_hotel.gd`, `road_charger.gd` (7), `pull_in.gd` (22), `streets_solid.gd` (104,414 walls), `story.gd` (175) all PASS.
- **Chrome verification (1 built BC7 page with `carry.py` [`COLR 1.33 MB + YARD 0.44 MB`], deleted via `trap` immediately after)**:
  - `bytesBeforeMove`: **`54.75 MB`** (`54,745,822` bytes; `0` parts before curtain; `-15.56 MB` vs `origin/main` `70 MB`).
  - `story_browser_check.mjs --mode story` (`dpr=1`): **43/43 PASS, `0` errors**, `ready 3.90 s`, Dewey `41–261 m` `median 16.7 ms / p95 16.7–16.8 ms / worst 17–50 ms (0 > 100 ms)`, footprint **`1,043 + 886 = 1,929 MB`** (`-73 MB` vs `origin/main` `2,002 MB`).
  - `story_browser_check.mjs --mode road` (`dpr=1`, all 15 stretches): **31/31 PASS, `0` errors**, `ready 4.41 s`, `ahead.missed=0`, `cross_little_sur_to_bixby max 16.8 ms / 0 > 100 ms`, `plaskett 990 + 979 = 1,969 MB`, end (post-reload `bixby`) `1,448 + 927 = 2,375 MB`.
  - `check_step_a_extras.mjs`: **PASS, `0` errors** (`beforeReadyParts=0`, `sawPlants/HousesMid/StreetMid/Parked=true`, `sawAudioClips=36`, `pf→pm→pf` switch, `bubDrawn=true`, `inclineStood=true`, `laterWaitingAfterQueue=0`).

## Merged `origin/feat/lighter` (`da310a3e`, Atum World `257baa32`) onto `feat/textures-smaller` · 28 December 2026

Merged `origin/feat/lighter` (`da310a3e` / Atum World `6c098fa8`) into `feat/textures-smaller` in both repos (keeping `feat/lighter`'s `PROJECT_STATE.md`, `story_programs.json.xz`, `sm_homes`, `sm_homes_2`, `Turf`, and `shell._leave()` tree-exit intact) and aligned Step A's `"_mid"`, `sm_parked`, and `sm_plants` parcels with `feat/lighter`'s resilience and tree-exit invariants:

- **Atum World (`257baa32`)**: hardened `Thicket.begin_bits()` (`_gen`, `_exited`, `failed`) and `Grove._open_kind()` so synchronous `remove_child(root)` before `footing.release_memory()` cancels queued `begin_bits` steps and prevents `follow()`/`fill()` from touching exited nodes or freed ground, and missing/corrupt plant assets mark `failed` cleanly (covered by `tests/anka_planting.gd`). Verified `node tests/page.mjs`, `python3 tests/circles.py`, `anka_browser.gd`, and full `sh tests/run.sh country` (`193 s`, `0` skips, `0` errors, including `ANKA PLANTING OK`, `ANKA ONWARD OK`, `ANKA ROAD ENDS OK`).
- **Wanderlust (`feat/textures-smaller`)**: aligned `sm_streets.gd` so broken `"_mid"` (`sm_street`, `sm_houses`, `sm_parked`) and `sm_plants` parcels rest and retry with exponential backoff (`_fail`, `_fail_plants`, `plants_resting()`), half-built parcels drop packs cleanly on `_exit_tree()` / `NOTIFICATION_PREDELETE`, and shared `sm_parked.pck` stays mounted across `_mid`/`_olympic`/`_shore` and drops on leaving Santa Monica (caught live by `story_browser_check --mode story` and covered by `tests/story_defer.gd`, 29 checks).
- **Headless verification**: `engine.py` (`257baa32`), `story_parcels.py`, `homes_once.py`, `story_defer.gd` (29), `story.gd` (175), `saves.gd` (58), `trip.gd` (53), `traveller.gd`, `start.gd`, `fort_point.gd`, `sf_hotel.gd`, `road_charger.gd` (7), `pull_in.gd` (22), `streets_solid.gd` (100,213 walls) all PASS.
- **Chrome verification (1 built BC7 page, default policy, then deleted)**:
  - `story_browser_check.mjs --mode story`: **43/43 PASS, `0` errors**, `ready 4.42 s`, footprint **`1,002 + 883 = 1,885 MB`** (vs `feat/lighter` `2,001 MB`, **`-116 MB`**).
  - `story_browser_check.mjs --mode road` (15 stretches): **31/31 PASS, `0` errors**, `ready 4.07 s`, `ahead.missed=0`, footprint **`875 + 938 = 1,813 MB`** (vs `feat/lighter` `1,901 MB`, **`-88 MB`**).
  - `footprint_bench.mjs` (`firstWire = 56.42 MB` vs `feat/lighter` `72 MB`, `0` parts before curtain; `deweyFrames max 16.8 ms / 0 over 50 ms` at `dpr=1` and `dpr=2`):
    - `dpr=1` (`0` errors): Room `709 + 884 = 1,593 MB` (`ready 3.60 s`, WASM `188.9/146.6`), Bubuey's `865 + 988 = 1,853 MB`, End `17/17` `1,050 + 918 = 1,968 MB` (WASM `320.7/272.3`).
    - `dpr=2` (`0` errors): Room `700 + 1,021 = 1,721 MB` (`ready 3.72 s`, WASM `196.9/151.3`), Bubuey's `851 + 1,222 = 2,073 MB`, End `17/17` `1,018 + 1,150 = 2,168 MB` (WASM `297.9/281.7`).
  - `check_step_a_extras.mjs`: PASS (`beforeReadyParts=0`, `sm_plants`/`_mid`/`sm_parked`/`7` clips fetched post-curtain, `pf→pm→pf` switch, `bubDrawn=true`, `inclineStood=true`, `0` errors).

## Step A deferrals, WASM heap step (`heap.mjs`), and approved BC7 textures (`feat/textures-smaller`, Atum World `3cfb28cb`) · 28 December 2026

Implemented and verified the narrower Emscripten WASM heap growth step, Step A post-curtain `index.pck` deferrals (keeping `sm_homes` untouched), and the lead's approved BC7 texture policy (`PROJECT_STATE.md` and `story_programs.json.xz` untouched):

- **WASM heap step (Atum World `1b435a95`, `tools/play/web/heap.mjs`, called by `story_web.py` and `godot/browser.py`)**: replaces Emscripten's `+20%` (up to `+96 MiB`) `_emscripten_resize_heap` growth step in `index.js` with `~4%`, min `8 MiB`, max `16 MiB` (failing the build if the snippet is not found exactly once; unit-tested in `tests/page.mjs`). Measured Before vs After on the identical `p_step_a_raw` page (`0` errors):
  - `WebAssembly.Memory.prototype.grow()` timing: Before `12` grows (`max 18.1 ms`, `p95 18.1 ms`, `sum 19.2 ms`) → After `26` grows (**`max 4.0 ms`**, `p95 3.8 ms`, `sum 11.5 ms`) — growing more often is 4.5× lower peak and 40% faster total, with no long frame from view detaching.
  - WASM allocated / Tab (`footprint -p`): Room `198.8 → 193.4 MB` (Tab `677 → 670 MB`), Highway 1 `plaskett` **`286.3 → 253.2 MB` (`-33.1 MB` WASM**, Tab `979 → 977 MB`), Highway 1 `bixby` `286.3 → 289.0 MB` (near `258 MB` committed; avoids the `+57.3 MB` jump to `343.5 MB` seen at End `dpr=2`, which dropped `343.5 → 299.3 MB` = **`-44.2 MB`**).
- **Step A deferrals (Wanderlust `413b5d2f`, Atum World `3cfb28cb`)**: moved assets unseen/unheard before leaving Dewey Street into `parts/` fetched right after the curtain lifts (`0` parts fetched before ready) and dropped via `Later.drop_pack()` once parsed:
  - `assets/sounds/everyday/sounds.bin` (`7.09 MiB`) split into 90 per-clip QOA files under `parts/assets/sounds/everyday/clips/` via `Bank.open_later()`;
  - unchosen traveller `assets/people/players/pm` (`1.90 MiB` raw / `4.45 MiB` BC7) parcelled to `parts/assets/people/players/pm.pck` (loaded on demand on `8` or saved `pm` restore behind curtain, then `drop_pack()`);
  - all remaining `data/story/sm_bubueys` files (`ground.jpg`, `mural.png`, `wall.jpg`, `tiles.png`, `place/room/yard/menu.json`) moved into `parts/data/story/sm_bubueys/room_light.pck` (`sm_bubueys.gd` uses `Pictures.load_texture()`);
  - `data/story/sm_plants` (`16.05 MiB`) parcelled to `parts/data/story/sm_plants.pck` (fetched at priority `0.0` right after curtain lifts, species built incrementally via `Thicket.begin_bits()` at `4 ms/frame`, `around=false` until built so `"start here"` waits behind curtain, then `drop_pack()`);
  - `data/story/sm_houses` and `data/story/sm_street` split at `400 m` from Dewey (`20` near house sections / `7` near street meshes stay in `index.pck`; `179` sections / `95` meshes move to `sm_houses_mid.pck` & `sm_street_mid.pck` under `"_mid"` in `ways.json`, leaving `sm_homes` and `ways[""]` untouched);
  - far-only parked car light copies (`defender_110`, `porsche_930`, `vw_t1`, min `635 m` away) moved to `parts/assets/cars/sm_parked.pck` (`Later` tracks dropped pack entries so SF's full car parcels replace stale VFS paths cleanly).
  - Step A RAW shrunk `index.pck` **`114.21 → 77.05 MiB` raw (`-37.16 MiB`)** and **`59.29 → 39.59 MiB` br9 (`-19.70 MiB`)**, with `0` visual change (`02_dewey_forecourt.png` `mean 0.001, p99 0, max 3`).
- **Approved BC7 texture policy (`--texture-format bptc` default, `--texture-format raw` opt-out, no S3TC anywhere for story textures)**:
  - All 9 baked lightmaps (`sm_dewey/{light0.png, tint0.png, shade.png}`, `sm_bubueys/room_light/{light0.png, tint0.png}`, `sf_golden_gate/{lobby_light, upper_light}/{light0.png, tint0.png}`) stay **RAW**.
  - All deferred part `>= 1 MB` textures (`people_lookout`, `sm_bubueys/{scans, plants, other, guests}`, `sf_bush/{scans, plants}`, `players/pm`) and all 5 first-download non-lightmap groups (`sm_dewey`, `sm_dewey_plants`, `model_y_scans`, `players/pf`, `sm_streets/cracks.png`) use **BC7**.
  - **Combined before (`61e492ea`) → after (Step A + `heap.mjs` + Approved BC7) Chrome `footprint -p` (`0` errors, `deweyFrames max 16.8 ms / 0 over 50 ms` at both `dpr=1` and `dpr=2`)**:
    - First download (`firstWire` Brotli-9): **`70.31 → 55.85 MB` (`-14.46 MB`, `0` parts before curtain)**; `index.pck` `114.21 → 87.21 MiB` raw / `59.29 → 45.54 MiB` br9; ready `4.40 → 4.02 s` (`dpr=1`), `4.78 → 3.79 s` (`dpr=2`).
    - **`dpr=1`**: Room `658+872 = 1,530 → 680+778 = 1,458 MB` (**`-72 MB`**); Bubuey's `785+1,123 = 1,908 → 806+989 = 1,795 MB` (**`-113 MB`**); End `17/17` `1,052+977 = 2,029 → 1,017+917 = 1,934 MB` (**`-95 MB`**, WASM `343.5 → 277.9 MB`).
    - **`dpr=2`**: Room `666+1,077 = 1,743 → 668+1,012 = 1,680 MB` (**`-63 MB`**); Bubuey's `843+1,364 = 2,207 → 777+1,226 = 2,003 MB` (**`-204 MB`**); End `17/17` `1,063+1,206 = 2,269 → 993+1,151 = 2,144 MB` (**`-125 MB`**, WASM `343.5 → 299.3 MB`).
  - **Checks**: `engine.py`, `story_parcels.py`, `story_defer.gd` (11 checks, RED-first), `story.gd` (169), `saves.gd`, `trip.gd` (53), `traveller.gd`, `start.gd`, `fort_point.gd`, `sf_hotel.gd`, `road_charger.gd` (7), `pull_in.gd` (22), Atum World `page.mjs` and `circles.py`, plus Chrome `step_a_bc7_extras` (`beforeReadyParts=0`, `pm` switch, `"start here"` `inclineStood=true`, `0` errors) all PASS.

## Travel-overlap check, Part B fixed-baseline attribution, and Part A opt-in texture compression (`feat/textures-smaller`, Atum World `a956d95c`) · 28 December 2026

Measurement and opt-in tooling pass (no default visual changes; `PROJECT_STATE.md` and `story_programs.json.xz` untouched):

- **Travel-overlap check (`31934275` vs `61e492ea`, `dpr=1`, all 6 runs `err=0`)**: holding the current place until the destination opens (fault `a` fix) showed **no `> 40 MB` regression** — Highway 1 (`bixby`) → Fort Point peak `2,135 → 2,066 MB` (**`-69 MB`**, WASM `-57.2 MB`), Santa Monica → Bush Street `1,772 → 1,774 MB` (**`+2 MB`**, WASM `0.0 MB`), distant Highway 1 stretches (`plaskett` → `bixby`) `2,038 → 1,974 MB` (**`-64 MB`**, WASM `-57.2 MB`). Highway 1 forest-floor check (P1 `b`, `31934275` vs `61e492ea`): `09_bixby_forest` `mean 0.179 / p99 1`, `10_little_sur_forest` `0.207 / 1`, `11_point_sur_forest` `0.180 / 1` (only animated surf foam moved; forest floor intact).
- **Part B — Where the fixed ~1.55 GB (`dpr=1`) / ~1.77 GB (`dpr=2`) comes from (`footprint -p`)**:
  - Empty Godot 4.7 web page (`0` extra programs, `19` built-in): `268 + 158 = 426 MB` (`dpr=1`, `1280×720`) and `271 + 434 = 705 MB` (`dpr=2`, `2560×1440`; **`+279 MB`** purely from `2560×1440` canvas/IOSurface/MSAA backing).
  - Shader program scaling (`0 / 150 / 300 / 450 / 664` of `story_programs.json.xz`): `426 / 497 / 598 / 674 / 758 MB` at `dpr=1` (`705 → 1,035 MB` at `dpr=2`) = **`0.500 MB/program`** (`0.414 MB` GPU ANGLE/Metal `tag 14` + `0.086 MB` Tab `tag 14`). Across the `664` programs (`39` shaders): `builtin:StandardMaterial3D` `220` (`33.1%`), `MODE_RENDER_DEPTH` `226` (`34.0%`), `USE_ADDITIVE_LIGHTING` `207` (`31.2%`), `DISABLE_FOG` `352` (`53.0%`).
  - Story Room toggles (`61e492ea`): directional shadow `2048 → 1024` saves **`6.0 MB`** exact (`OwnGfx`/`glTex`), positional shadow atlas `4096 → 2048` saves **`0.0 MB`** (unallocated); `MSAA 4× → 2×` saves **`33 MB`** GPU (`dpr=1`) / `23 MB` `OwnGfx` (`dpr=2`), `MSAA off` saves **`62 MB`** GPU (`dpr=1`) / `47 MB` `OwnGfx` (`dpr=2`); `scaling_3d/scale=0.5` saves **`47 MB`** GPU at `dpr=1` (`0 MB` at `dpr=2`, already applied by `Panel.fit()`); halving the WebGL canvas (`2560×1440 → 1280×720` at `dpr=2`) saves **`251 MB`** GPU (`OwnGfx -149 MB`, `IOSurface -62 MB`).
  - Tab `690 MB` split (`dpr=1` Room): `151.7 MB` WASM committed (`198.8 MB` alloc), `114.2 MB` `index.pck` in JS MEMFS, `~171 MB` V8/WASM JIT/Blink base, `213 MB` Chrome C++/WebGL client `tag 14`, `34 MB` WebGL transfer ring, `~6 MB` misc.
- **Part A — Opt-in `--texture-format {raw,bptc,s3tc}` (default `raw`, Atum World `a956d95c`)**:
  - Offline audit of all **111** raw `>= 1 MB` textures (`411.5 MB` VRAM, `21.76 MB` Brotli-9 wire): BC7 `102.9 MB` VRAM (`-308.6 MB`, wire `+30.04 MB`, first-DL `+9.46 MB`); S3TC `82.0 MB` VRAM (`-329.6 MB`, first-DL `-0.60 MB`); 9 baked lightmaps in BC7 `89.0 → 22.2 MB` VRAM with smaller wire (`7.02 → 6.03 MB`) and `6–13×` lower error than S3TC or Half-Raw; Hybrid (9 lightmaps BC7 + 102 S3TC) `84.0 MB` VRAM (`-327.6 MB`), first-DL `-0.11 MB` (`< 70 MB`).
  - Live RAW vs BC7 (`--texture-format bptc`) 3-point footprint (`footprint -p`): `dpr=1` Room `1,530 → 1,402 MB` (**`-128 MB`**), Bubuey's `1,908 → 1,741 MB` (**`-167 MB`**), End `2,029 → 1,883 MB` (**`-146 MB`**, `0` errors); `dpr=2` Room `1,743 → 1,676 MB` (`-67 MB`), Bubuey's `2,207 → 1,897 MB` (**`-310 MB`**, GPU `-266 MB`), End `2,269 → 2,253 MB` (GPU `-102 MB`). Actual `index.pck` `br9`: `59.29 → 68.06 MB` (`+8.77 MB`).
  - Verified software fallback with `EXT_texture_compression_bptc` hidden (`ready=true` in `5.01 s`, `compressedBptcCalls=0`, `0` WebGL/JS errors; Godot GLES3 converts to RGBA8 in WASM with zero extra download).
  - Saved 11 full-resolution RAW/BC7 PNG pairs, 3 Hwy 1 `31934275`/`61e492ea` pairs, 200% worst-patch crop sheets, `texture_table.md`, and `part_b_breakdown.md` in `~/Wanderlust-native/work/neon/textures_compare/`.
  - Headless verification: `engine.py`, `story_parcels.py`, `sf_hotel.gd`, `fort_point.gd`, `story.gd` (169), `saves.gd` (58), `trip.gd` (53), `traveller.gd`, `traveller_breaks.gd` (31), `start.gd`, `road_75km.gd`, `pull_in.gd` (22), `crossing.gd`, `onward.gd`, `streets_solid.gd`, `road_charger.gd` (7), plus Atum World `page.mjs`, `circles.py`, `shader_names.py`, `shader_pictures.py`, `anka_pictures.gd`, `anka_browser.gd`, `anka_underfoot.gd`, `anka_trip.gd` (67), `anka_contact.gd` all PASS.

## Houses from 850 to 1,280 m · 28 December 2026

`feat/the-town-3`: Opus's third stretch (`db244df4`, Atum World `c94ab026`), 122 houses, 265 with the two before, and data only: not a line of the game changed. A court of 41 bungalows reads as one estate; where crowns had torn 18 of them in the laser survey they stand on their outlines in the map with their neighbours' roof. Outlines, heights and roofs measured, kinds inferred, wall colours, windows and gardens invented. 4.3 MB to fetch (gzip), at most 37 draws more, 24 ms the longest frame at 25 mph on the M2 mini. Shade up to 60 m instead of 45 was measured and left: no fewer draws.

Checked together: all headless tests of the story, 5,576 lanes and turns with none narrower, no wall too near either way, 43 + 31 checks in Chrome without an error, footprint 2,002 MB after the story and 1,904 on Highway 1, 70 MB before one can play. On Dewey Street no picture over 50 ms; three over 100 at the start in the room (worst 600), two of 183 at the looks between there and the sea.

The check can now play on another Mac (`story_browser_check.mjs --on SSH_HOST --url PAGE`, a hidden Chrome with a profile of its own that is removed afterwards). First runs on the owner's MacBook Air M2 at its sharp screen (`--dpr 2`), hidden and idle, page `v-6ab4bf16eef7`: 43 + 31 checks without an error. The picture that the check takes at each stop halts the page there for about 0.9 s, so a run that measures frames takes none: 55 stops over 100 ms with pictures, 15 without. Dewey Street had 33 to 50 ms and 28 stops over 100 ms the first time, 16.7 and 4 the third time, at the sharp screen and at an ordinary one: macOS keeps the compiled Metal pipelines of Chrome outside its profile, and a first visitor has them made beside the drive. All numbers from the mini, here and before, are those of a returning visitor; a way to measure a first visit there is being built. Footprint 2,279 MB after the story, 2,841 with two stretches of Highway 1 at the crossing to Bixby (mini 2,160). The offline step had never cut the line on a published page, whose parts lie in folders named by their content; it does now.

## Memory: packed files are not held twice · 28 December 2026

`feat/lighter`: Neon's `feat/one-trip` (`61e492ea`, Atum World `6a1c14f5`, reviewed by Astra, its eight findings mended) put together with the houses. Two joints by hand: the light of a finish in `sheet.gd` may be three colours and comes from the bytes that were handed over; when the streets go, a part that was begun is shut and one that was not gives back what came.

Two faults that only showed when both were together or in the engine's whole test run: trees went on growing on other threads on a ground that had been given back (`shell.gd`, 564 errors in a build with threads), and a road no longer ended before a broken stretch of its own (Atum World `6c098fa8`).

In Chrome on the M2 mini: 43 + 31 checks, no errors, the pictures as before. Footprint after the story 1,049 + 952 MB (1,088 + 960 before), on Highway 1 950 + 951 MB (1,039 + 953). Dewey Street at most 50 ms a frame, the page opened again at the highway in 8.7 s (10.8). Still 72 MB before one can play; the next batch takes that to about 56.

## Every lane keeps its room · 28 December 2026

Astra's second look at `feat/the-town-2`, mended by Opus (`5ed7d977`, Atum World `e0fef0f8`) and assembled with Atum World `5e5e269b`. All 5,576 lanes and turns of the town measured against what stops a car in the running game: 16 trunks and poles stepped aside, 39 parked cars moved to the kerb, 19 drives went along with the houses beside them. None has less room than on main but one gap of 8 cm, now 5, where no car fits. The build ends with an error if that changes. Plain houses are compared part by part with the measured ones, and none stands in one.

Page `v-28d7e55dd0f0`, on both of the owner's links: 43 + 31 checks in Chrome on the M2 mini, no errors. Dewey Street 16.7 ms a frame, at most 67 ms; the room at the start 667 ms once; Fort Point 150 ms once; footprint 1,088 + 960 MB after the story, 1,039 + 953 MB on Highway 1; 72 MB before one can play. The moved trees, poles and parked cars looked at in the pictures.

## Houses from 420 to 850 m, assembled, and Astra's review · 28 December 2026

`feat/the-town-2`: Opus's second stretch, 114 houses as a parcel of its own, and the first one again with porches, window groups, blades and planted strips. Astra: "fix first", ten findings; what is in the engine and in the generators is with Opus.

Mended here in `sm_streets.gd`, each with a check in `tests/story.gd` that failed first:

- Whoever left the town while a parcel was being built left its file in memory (29 MB for the second stretch). All of it goes with the streets now, also when the node that fetched it went first.
- A parcel that arrived broken counted as a finished street, without houses. It is thrown away and fetched again after 2, 4, 8 and then every 15 s, and the curtain knows that the street is not whole. Houses of the plain kind as well.

`tests/streets_solid.gd` had stopped at parcels without parked cars and then held the machine for 22 minutes; it knows them now.

In Chrome on the M2 mini: 43 story and 31 Highway 1 checks, no errors. Dewey Street 16.7 ms a frame, at most 50 ms; three pictures over 100 ms in the room at the start (583 at worst), two of 183 ms while looking along the way to the sea. A first run, beside other jobs and with the memory swapped out, had six pictures of up to 483 ms at 43 m; the second run did not. Footprint 1,106 + 956 MB after the story. 71.4 MB before one can play, 1.4 over the limit: the picture of the lawns has a second half for the wheel tracks. 684 shader programs recorded; 36 of the story are not made beforehand, all of them after Santa Monica. The check asks again until somebody sits in the car.

## Astra's review of Step 2 memory & staging fixes (`a–h`, `feat/one-trip`, Atum World `6a1c14f5`) · 28 December 2026

Reviewed at `cd2a8e93` / `9d6a660c` ("fix first"); all eight faults (`a–h`) were verified failing RED on the old code before mending:

- **P1 a (`road.gd`, `stretch.gd`, `story.gd`)**: Removed destructive pre-start trimming (`Stretch.trim_heavy()`, `Road.start()` pre-read loop, and `story.gd:_trim_town_for_travel()`); occupied stretches and mounted towns are now freed only after the destination opens, and malformed destinations are marked unready in `ready_stretch()`. Covered by `tests/anka_browser.gd` (`road_jump_and_cap`) and `places/bixby/tests/fort_point.gd`.
- **P1 b (`stretch.gd`)**: `Stretch.Reader` now checks `_preloaded_tex` for `.webp` and `.atex` before disk in both floor-only (Phase 3) and full-plants (Phase 5) paths so staged Highway 1 stretches (`bixby`, `little_sur`, `point_sur`) keep their forest floor (`below`). Covered by `tests/anka_browser.gd` (`staged_floor_and_network`). (One fixed view in each of those three stretches will be added to the next visual/texture pixel comparison.)
- **P2 c (`later.gd`)**: Added Godot PCK directory inspection (`_pck_entries()`) before mounting so stale VFS entries after `drop_pack()` never validate a wrong replacement parcel, and tracked dropped folders across all proofs (only when a parcel was actually mounted, leaving local desktop folders intact). Covered by `tests/anka_browser.gd` (`coming`).
- **P2 d (`footing.gd`)**: Copies `plan.slope` (`duplicate(false)`) before erasing `y`/`points` so reusing the caller's plan preserves heights. Covered by `tests/anka_streets.gd` (`from_bytes`).
- **P2 e (`stretch.gd`, `town.gd`)**: `Stretch.take()` calls `town.set_network(net)` after `town.take()`, and `Town.network()` keeps `_preloaded_net` until `Town.close()` so `network()` works repeatedly and `Footing._find_streets()` / `gets_out()` reject closed yards even after staged `network.json` is consumed. Covered by `tests/anka_browser.gd` (`staged_floor_and_network`) and `tests/anka_streets.gd` (`from_bytes`).
- **P2 f (`later.gd`)**: `Later.bring()` preserves all callers' callbacks and proofs across queued, in-flight, and retried fetches. Covered by `tests/anka_browser.gd` (`coming`).
- **P2 g (`town.gd`)**: `Town.read_from_bytes()` accepts optional `land_bytes` and returns `{}` cleanly with a warning when `slope.over == "land"` is missing land bytes. Covered by `tests/anka_streets.gd` (`from_bytes`).
- **P3 h (`later.gd`)**: Truncates and unlinks rejected or half-written temporary `.pck` files immediately via `_unlink_temp()`. Covered by `tests/anka_browser.gd` (`courier_pack_chunks` across `1`, `1 MiB`, `1 MiB + 1`, and `2 MiB - 55` byte boundaries plus mid-stream failure, and `coming`).


## Astra's review of the first 300 m · 28 December 2026

"Fix first", PR #113 and Atum World #104. Eight faults; what a headless test can see failed on the old code first.

- One walked and drove through the new houses. `homes.begin(folder, bits, footing)` tells the ground their walls, and `sm_streets.gd` passes the ground. `tests/story.gd` walks into one.
- The car drove into a lane that had been closed after it was chosen; it said "stuck" when told to go where it already stood; it could count a lane that was named twice as the farther one; its search failed on a lane of 14 km and could miss the quicker way where lanes do not quite meet. All in the engine, tested there.
- The check in Chrome now demands that the car leaves the drive to the left, and that it stands before the page is opened again.
- With Opus, before the town goes on: a drive that goes through a hedge at (190, 1010), and the outlines of the town's old houses, which are still ground where nobody may stand. 51 of 66 houses have more than 3 m² of that in their gardens.

## The first 300 m of town, assembled · 28 December 2026

`feat/the-town`: Opus's houses, gardens and level Incline (`930481ab`) and Neon's hitch fix (`957fc96b`) on main, with Atum World's `feat/the-town` (its #104). Page `v-b7ce1a9f03d1`, Chrome on the M2 mini: 41 story and 31 Highway 1 checks, no errors, 686 programs recorded. Setting off on Dewey Street no picture takes longer than 33 ms (117 to 158 before; three of 133, 150 and 583 at the start in the room); the Incline is steady at 17; the page opened again at the highway is whole after 8.3 s. First download 70 MB, which is the limit. Footprint of tab and graphics 1,074 + 942 MB after the story, 1,015 + 952 on Highway 1.

Found in the pictures: the car that was told to drive itself left the drive to the right, went round the planted island at the end of Dewey Street and over its kerb, and came back past the drive. The engine took the nearest lane wherever it led. It weighs the whole way now, turns left out of the drive and is on 23rd Street some 20 s sooner. Found on GitHub: a car's way back into its lane depended on how fast the machine was, so that `anka_driver.gd` ended elsewhere each time and once not at all.

Seen and not yet good: pavements and pale walls near white, walls with few windows, lawns without blades (with Opus, before he goes on to Bubuey's); wide pale concrete on Olympic Boulevard and at Colorado Avenue; empty lots there.

## Web memory Step 1 (evaluated & startup-parceling dropped) + Step 2 CPU/WASM peaks (`feat/one-trip`, Atum World `cd2a8e93`) · 28 December 2026

Merged `origin/feat/the-town` (`31934275` / Atum World `a8653d7c`, PR #113 & Atum World #104) into `feat/one-trip` on both repos and measured `dpr=1` `footprint -p` (Tab + GPU) at Room, Bubuey's, and End (17/17 `sf_bush`), plus `story_browser_check.mjs` (`story` & `road`) and fixed-view pixel diffs:

- **Step 1 startup-parceling (measured, then DROPPED — did not pay for its complexity)**:
  - Moving `data/story/sm`, `sounds.bin`, `sm_plants`, `sm_homes`, `sm_houses`, `sm_street`, `sm_dewey` outside, `model_y`, and `players/{pf,pm}` out of `index.pck` (`120 → 29 MB`, `firstWire 64.43 MB = 29.96 base + 34.47 parts`) saved only `70 MB` at End (`2,066 → 1,996 MB`, below the `~80 MB` threshold), **regressed** Room (`1,516 → 1,534 MB`, `+18 MB`) and Bubuey's (`1,900 → 1,952 MB`, `+52 MB`) because Chrome Blink/V8/PartitionAlloc pages dirtied by 79 `fetch()`es + 8 `.pck` mounts outweighed macOS-compressed read-only `index.pck` pages, slowed boot `+1.0 s` (`4.55 → 5.54 s`), and introduced Dewey (`66.7 ms`) and forecourt (`550 ms`) hitches.
  - Dropped all startup-parceling changes; kept only the low-complexity pieces: chunked 1 MiB `Later.bring()` with `courier.release()` & MEMFS pre-size in Atum World, immediate `BUBUEYS_PARCELS` drop after mount in `story.gd`, and omitting unused `sm/buildings.json` in `story_web.py` (`firstWire 70.43 → 70.34 MB`, `0` parts before play).
- **Step 2 shader-program splitting (measured on 686-program page, SKIPPED)**:
  - Full `programs.json` (`progs=596`, `missed=6`, `ready=6.87 s`): `659 + 918 = 1,577 MB`.
  - Early-only (`progs=431`, `missed=77`, `ready=7.52 s`): `667 + 934 = 1,601 MB` (`+24 MB` worse).
  - Empty (`progs=254`, `ready=9.54 s`): `690 + 961 = 1,651 MB` (`+74 MB` worse). Live synchronous ANGLE/Metal shader compiles allocate more memory than pre-linked `ahead.js` programs.
- **Step 2 CPU copies & WASM parsing peaks (KEPT, zero visual change; Atum World `cd2a8e93`)**:
  - Engine: `display/glb_meshes.gd` streams `.glb.bin` buffers via `FileAccess.seek()/get_buffer()`; `vehicles/car.gd` reads unique `cabin.glb.bin` directly via `Bodywork.read()`; `planting/growth.gd` uses zero-copy offsets instead of `.slice()`; `streets/footing.gd` erases `slope.y` immediately and clears `_net_ref` on release; `fronts/fronts.gd` frees `_walls/_grid/_strips` after `begin_boxes()`; `people/player.gd` clears `bytes/state/doc` before loading textures; `environment/scanned.gd` + `landscape/ground.gd` add `put_texture()`, `release_raw_names()`, and `Ground.warm()` (freeing diffuse before normals); `onward/stretch.gd` + `onward/road.gd` add `trim_heavy()` and free obsolete distant stretches before decoding incoming `land.bin` via `Stretch.Reader.begin(..., consume_staged=true)`.
  - Game (`story.gd`, `sm_streets.gd`, `sm_dewey_block.gd`, `story_web.py`): `_trim_town_for_travel()` + `trim_heavy()` before `candidate.start()` on web (after remote files arrive), `Surface.warm()` + `release_raw_names()` right after `_road_look()`, `old_net.release_memory()` & `last.footing.release_memory(); last.close(); last.free()` on town/road handoff, and immediate `BUBUEYS_PARCELS` drop.
  - **Measured BEFORE (`origin/feat/the-town` `31934275`) vs AFTER Step 2 (`dpr=1`, `0` errors)**:
    - **WASM linear memory peak**: Bubuey's **`238.5 → 198.8 MB` (`-39.7 MB`)**; End (17/17) **`343.5 → 286.3 MB` (`-57.2 MB`, committed `287.3 → 258.6 MB`, `-28.7 MB`)**; `tag 14` (WASM+C++) `-21 MB` Room, `-46 MB` Bubuey's, `-20 MB` End.
    - **`footprint_bench.mjs` (`tab + gpu`)**: Room `651 + 903 = 1,554 → 654 + 865 = 1,519 MB` (`-35 MB`, `ready 4.42 → 4.57 s`, `firstWire 70.43 → 70.34 MB`); Bubuey's `774 + 1,139 = 1,913 → 808 + 1,137 = 1,945 MB` (`+32 MB`, V8 `tag 16` transient `+80 MB`; Dewey `over50 = 0`, `max = 16.8 ms`); End `1,037 + 990 = 2,027 → 1,046 + 987 = 2,033 MB` (`+6 MB`).
    - **`story_browser_check.mjs`**: `--mode story` **43/43 PASS, 0 errors**, `1,032 + 937 = 1,969 MB` (**`-47 MB`** vs `v-b7ce1a9f03d1` `1,074 + 942 = 2,016 MB`); `--mode road` (15 stretches) **31/31 PASS, 0 errors**, `927 + 939 = 1,866 MB` (**`-101 MB`** vs `1,015 + 952 = 1,967 MB`, Tab `-88 MB`).
    - **Pixel diffs (`BEFORE` vs `AFTER Step 2`)**: `02_town_0250_on.png` `MAE 0.0023/255 (diff>2: 0.00%)`, `03_bubueys_counter.png` `MAE 0.0530/255`, `04_bush_end.png` `MAE 0.5792/255 (max 2, diff>2: 0.00%)`; `01_room.png` visually identical (toast faded slightly earlier).
    - **Tests**: Wanderlust headless `story_parcels.py`, `traveller_breaks.gd` (31), `saves.gd` (58), `trip.gd` (53), `traveller.gd`, `fort_point.gd`, `story.gd` (169) all PASS; Atum World `page.mjs`, `circles.py`, `shader_names.py`, `shader_pictures.py`, and `tests/run.sh streets` (169 s, 0 SKIP) all PASS.

## Astra's review of the way to the sea: nine faults mended · 28 December 2026

Reviewed at `35540bd4` ("fix first"), PR #112. Atum World `1c4f2784` (its #103). What a headless test can see was seen to fail on the old code first (`tests/story.gd` `_the_sea`, 14 checks; `anka_bits.gd`, `anka_browser.gd`, `streets.py` in the engine).

- "Start here" on the Incline or the highway from another city ended at the guest room. `_enter_scene` now goes to the place of the stop also when it has no house.
- `N` pressed just before a stop gave two: the car rolled on behind the curtain into the radius, and then the jump went to the one after. Nothing counts behind the curtain.
- The maps out of OpenStreetMap carried what people tag houses with: 1,027 parcel numbers of the county, addresses, some telephone numbers. No names of owners. No tool here reads them. Taken out of all seven maps and of `services_overpass.json`, and the engine's map tool keeps none any more. Outlines and names are unchanged. **They remain in the history of `main` since 27 December**; rewriting it is the owner's decision.
- A trip saved by the sea opened on a page in a town without its streets, which then popped up. More than 250 m from a town's entry it opens behind the curtain, like a journey, and waits for what still has to be fetched. That wait counts as for other places (a minute, or eight seconds without a line), and it says so if something is still missing.
- Downloads for a stretch that somebody turned back from ran on. `sm_streets.gd` and `sm_coast.gd` let go of them 150 m beyond where they ask, and when the town goes.
- Railings and parked cars were added to the walls again at every return: 6,480 numbers each time. The ground knows them now.
- The legs to the Incline and the highway counted 3.5 and 2.5 km. The route has 5,246 and 627 m.
- After going from the sea straight to a city the eye still saw 60 km there. The bay gives the camera back its own reach when it goes.
- The check in Chrome let `N` help when the car had not reached the highway by itself. It has to get there now, and the page is opened again there: the streets must stand when the curtain lifts.

Found by the new test: a stretch being built kept the loop from letting go of those after it.

## To the sea, assembled with the views · 28 December 2026

`feat/to-the-sea`: `feat/dewey` at `ad7ffe60` (Berkeley Street to Ocean Avenue, the California Incline, Pacific Coast Highway) on top of `feat/views-and-you`, with Atum World `b939999a` (`feat/to-the-sea` there: `feat/guest-room` at `d5b97245` on main).

Mended while assembling: `N` and "Start here" on the Incline and the highway set the car across the road facing north, and the streets were built while one watched. In the same town a jump now goes through the curtain (`_jump_in_town`), into the nearest lane that leads to the next stop (`_move_to_lane`, `_way_on`), and the curtain waits until the sections of the town, the stretches of street and the bay stand (`sm_streets.gd` `around`). The story test asks for the lane, the heading and that everything stands.

The check in Chrome went from breakfast straight to San Francisco, so the new streets would have been published without a shader recorded or a picture seen. It now looks at six places on the way, jumps to the Incline, drives down to the highway and gets out there (`tools/story_browser_check.mjs`, 4b). 687 programs recorded anew. Page of 28 December, M2 mini: 40 story and 31 Highway 1 checks, no errors, none missed; 16.7 ms a frame on the Incline, one of 67; two of 150 to 167 ms where the eye was set down 2 km on; on Dewey Street 150 ms at 46 m and once 567 ms at the start (Neon has found and mended the cause, `feat/one-trip`, for the next assembly). Footprint of tab and graphics 1,087 + 980 MB after the story, 1,057 + 945 on Highway 1. 68 MB before one can play, 854 MB in all.

## Astra's review of the views: six faults mended · 28 December 2026

Reviewed at `1cc71769` ("fix first"); each was seen to fail in a test before it was mended. Atum World `1f1c927e` (its #102).

- A jump by `T` or `N` while somebody walked to the car, got in or got out left them on their way to the old door: the figure stayed up to 2 km behind, or they were taken into the seat six seconds later. `story.gd` `_let_go()` ends the way, the crossing and the camera's easing wherever somebody is set down; `ride.set_down()` shuts the door.
- The camera came flying from the old place when the shoulder view was chosen after a jump. Same cause; a change of view ends the easing too.
- The eye went into the parked car on ground above sea level, and through a shut door at their back. Mended in the engine.
- `V`, `8`, `F` and `N` worked under the open list of stops. The list has the keys to itself now.
- Tests did not see any of it. New `tests/traveller_breaks.gd` (31 checks, 10 s) goes through all of these and a save half through the door; the check in Chrome asks that somebody is seen getting in.

Found by that test: after a jump to a place not yet built one stood at height 0 and rose out of the ground for half a second. The place now comes before whoever stands in it. `tests/story_parcels.py` knows the players' folder.

## Views and the player's figure, assembled and on the link · 28 December 2026

`feat/views-and-you` with Atum World #101 (`89d1b69e`, merged as `34ffba4a`). Reused: the older game's distances, the engine's boom, the two Rocketbox figures Astra prepared, the engine's walker and ride. The first page (12:32) had nobody in it because `tools/story_web.py` did not name the new folder; 60 checks passed all the same, and only the pictures told. Checks now ask for the figure, for both travellers and all four views. 649 shader programs recorded anew. Second page: 34 + 31 checks, no errors, pictures looked at one by one (room, forecourt, both travellers, boarding, four views, the first bends). Frames and memory are in [the project state](PROJECT_STATE.md).

## Two figures beside the story · 28 December 2026

Pinned Atum World `145d8c1c` on feat/the-traveller. The [traveller test](places/bixby/tests/traveller.gd) sets each player on a 12 cm kerb. The engine tests cover planted feet, turns, the wheel and a cut during boarding. The [lab note](docs/traveller.md) records the fixed views, the ankle scale fix and the remaining checks.

## Houses and gardens on the first 300 m, whole · 28 December 2026

Branch feat/dewey, with Atum World `feat/guest-room` (`263da1d8`). From Dewey Street along 23rd Street 66 houses in 18 squares stand under their own roofs, with windows, doors, steps, garages, chimneys and gutters, in gardens with lawns, beds, drives and paths where the photographs show them. [What is measured, inferred and invented](places/bixby/sources/streets/sm/README.md#houses-and-gardens-whole) · [pictures beside the photographs](places/bixby/docs/sunset_park.webp) · [what it costs](places/bixby/STATE.md).

**Decisions.** Every slope of a roof is a plane in the laser's points, so a house has the form it has there, and no kit of roofs. What a wall looks like is inferred from size, height, roof and form, and said so. Colours of roofs come from three summers of photographs, paint is invented. No house was looked at one by one. This is the first slice: the way on to Bubuey's keeps its plain houses until this one is approved.

**Mended on the way.** The park above the California Incline had hung down in teeth: the road's bed reached through the bluff, one gully was cut off, and the coarse model of the park stood 4 m too high. A first repair let the road's right half climb to the park. Both are gone, and across the Incline the ground is now as level as before (1.41 m at its joint with the highway, 1.54 before). Crowns of low fan palms were pressed flat because only tall ones had been grown: there is a low one now, and two more date palms.

**Went upstream:** `tools/houses/planes.py` and `homes.py`, `tools/streets/gardens.py`, `architecture/homes.gd` with `roofing.gdshader`, gardens in `streets/sheet.gdshader`, banks in `tools/measuring/ground.py`, square hedges, each tested in two settings.

**Checks.** The engine's part `country`; story 138 checks, saves 58, trip 53, pull-in 22, start and Fort Point OK, `tests/streets_solid.gd` with 42,057 walls and none too near the way; Chrome, see STATE.md. **Put right:** the hand-in of the slice before this one and the message of merge `ad7ffe60` said saves 48 and trip 31. The logs of that state say 58 and 53.

**Open.** The way on to Bubuey's. Blades on the lawns. Trees and houses farther than some 90 m from the way. The story's list of shaders has to be recorded anew.

## From Bubuey's down the California Incline to the sea · 28 December 2026

Branch feat/dewey, with main of #109. The town of Santa Monica goes on for six kilometres: Stewart Street, Olympic Boulevard, Lincoln and Santa Monica Boulevards, Ocean Avenue, the California Incline and the first 500 m of the Pacific Coast Highway, before the fires of January 2025. One drives there from Bubuey's without a cut, also with G. [What is measured, inferred and invented](places/bixby/sources/streets/sm/README.md#from-berkeley-street-down-to-the-sea) · [beside the photograph](places/bixby/docs/to_the_sea.webp) · [what it costs](places/bixby/STATE.md).

**Decisions.** The bluff is a mesh of its own out of the laser, in a hole of the town, whose ground every eight metres would have flattened it. New stretches travel as parcels and leave again with everything they brought. What is built while somebody drives is built 4 ms a frame.

**Found on the way.** The page that measures the drive had dressed the streets twice since it was written, so its numbers for the way to breakfast were too high. A browser without threads stood still for up to 0.86 s where the sea came, for 0.1 to 0.25 where a stretch did. A stretch that had just been left was fetched again at once. A stretch left while it was still being built stayed in memory for good, because its waiting work held it; `Bits.drop()` lets go of it.

**Went upstream** to Atum World, `feat/guest-room`: banks and bluffs, streets on a shelf, lanes of concrete, balustrades, footbridges and viaducts, traced surfaces, faster cutting of large towns, and work done bit by bit for streets, signals, parked cars, fronts and the sea, each with a test in two settings.

**Checks.** The engine's parts `streets` and `things`, `tests/streets_solid.gd` (way, sea, things: 30,603 walls), `tests/story.gd` (138 checks), `tests/saves.gd`, `tests/trip.gd`, `tests/start.gd`, and Chrome over the whole way, with no frame over 38 ms in three drives.

**A wrong claim put right.** This entry named `tests/story.gd` as passed when it was first committed (3f80eb90). It was not: a log from before this work had been read. The test, and `tests/saves.gd`, still held the Incline and the highway for unbuilt cuts. They say now that one drives to both, that N and "Start here" set one down on the road there, and that a stop still unbuilt has no such button.

**Open.** The story's list of shaders has to be recorded anew. No people, traffic, trains or lifeguard towers. Not measured: a MacBook Air, Safari, the whole story on this drive. The coast to Malibu Pier.
## Dewey Street spike diagnosis/fix and start-of-story footprint breakdown (`feat/one-trip`, Atum World `ccf35e57`) · 28 December 2026

Merged `origin/feat/the-coast-alive` (`3e1adb8e`) and engine `origin/main` (`f9c00f03`, PR #100), diagnosed the deterministic ~117 ms warm (~350 ms cold) Dewey Street frame spike on the way to breakfast via Chrome CDP tracing + headless microsecond profiling, fixed all four CPU causes in Atum World (`6ccd2aa4`, `2d6e992e`, `ccf35e57`, pinned in `places/bixby/atum.lock.json`) with zero visual change, and measured the start-of-story memory footprint breakdown (`dpr=1`, measurement only, no code changes).

- **Root causes of the Dewey Street spike (0–200 m)**:
  1. `streets/network.gd:route()` ran unheuristic O(V²) linear-scan Dijkstra with Dictionary lookups over all 1,931 Santa Monica lanes (`7–13 ms` native, `25–40 ms` WASM per call), and `streets/traffic.gd:_lane_for()` called it for all 6 lanes within 24 m before sorting (`44.9 ms` native / `~140–159 ms` WASM on `KeyG` at `10.9 m`), then `_stray()` called `_lane_for()` again on the next frame, and `_stray()` + `_rejoin()` called `route()` twice back-to-back at `33.8 m` (`70.8 ms` WASM).
  2. `streets/traffic.gd:fits()` ran lazy repeated O(V × passes) scans allocating `Array(next)` + closures (`7.4 ms` native / `~25 ms` WASM on the first `KeyG` because `cars = 0`), while `streets/driver.gd:go()` called `_ends(to)` twice (`_ends()` + `_aim()`).
  3. `vehicles/way_back.gd:think(8)` ran 8 hybrid-A* steps (~400 calls to `footing.body_clear()` scanning 235 `blocks` with 2 `Vector2.length()` `sqrt`s each + per-wall `_stretches()` arrays) synchronously in one frame (`54.2 / 30.9 / 23.3 ms` native across the first 3 frames after `KeyG`).
  4. `planting/hedges.gd:_piece()` built `_leaves()` (~1,000 twig quads) for a full 9 m hedge piece in one frame (`12–20 ms` native / `50–83 ms` WASM).
- **Fixes (Atum World `6ccd2aa4`, `2d6e992e`, `ccf35e57`; Wanderlust `sm_streets.gd`, zero visual change)**: binary min-heap A* with flat typed arrays and guarded admissible Euclidean heuristic (`network.gd`), O(V+E) reverse-edge queue `fits()` + score-first lazy `_lane_for()` + deduped `_rejoin()` route + 3 ms `WayBack.think(8, 3000)` budget (`traffic.gd`, `way_back.gd`), `_ends` reuse + loose-lane caching (`driver.gd`), boot `fits()` warmup after `traffic.stand()` (`sm_streets.gd`), allocation-free `body_clear()` (`footing.gd`), and 3 ms incremental `_leaves_step()` emitting bit-for-bit identical hedge meshes (`hedges.gd`).
- **Chrome verification (`--only-stretches bixby --no-pack`, `dpr=1`, `0` errors, `ahead.missed=0`)**:
  - `10.9 m` (`KeyG` / 45 m bucket): **`117–158 ms` warm (`~350 ms` cold) → `50.0 ms` warm / `50.1 ms` cold** (`0–102 m` warm `top3 = [50.0, 33.3, 16.8]`, `0 > 50 ms`; `33.8 m` rejoin spike `70.8 → 16.8 ms`; hedge spikes gone). Residual `50.0 ms` at `10.9 m` is `hud.say()` rasterizing 8× `256×256` FreeType glyph atlas textures on the first toast plus `~9 ms` WASM `driver.go()`. Occasional `100–200 ms` `GPUTask` stalls still appeared non-deterministically at `100 m` cold / `159 m` warm in one run while flat `16.8 ms` in the other (shared-machine GPU/memory contention).
  - Headless suites green: `engine.py`, `story_parcels.py`, `trip.gd`, `streets_solid.gd`, `fort_point.gd`, `saves.gd`, `story.gd` (132 checks); engine `circles.py`, `shader_pictures.py`, `page.mjs`, `anka_contact.gd`, `anka_hedges.gd`, `tests/run.sh streets`.
- **Start-of-story footprint breakdown (`dpr=1`, Dewey room before driving, measurement only)**: `526 MB` Tab + `894 MB` GPU = **`1,420 MB`** (`glTex 191.7 MB` across 144 textures, `glBuf 80.4 MB` across 4,468 buffers, `glRb 28.1 MB` 4× MSAA, `203` pre-compiled programs, `92.0 MB` `index.pck` in MEMFS; see `docs/story-slice.md` for the top-10 table).

## 75 km of Highway 1 and Fort Point's second pass, assembled · 28 December 2026

`feat/the-coast-alive`, with Atum World #100 (`ae806ce2`). Neon's 15 stretches and pull-ins, Fable's second pass at Fort Point, 583 shaders recorded anew. Two reviews by Astra, thirteen faults mended (entries below). Found while assembling: Fort Point and Bush Street share a parked car whose parcel was thrown away on leaving the first (`_detach_road(next_road, next)`); the page's check listened to the café for a third of a second; the engine's suites `streets` and `country` say SKIP and pass where `npm ci --prefix tools/streets` was not run, and `country` was in fact red. Stops carry no numbers in their names. Chrome: 29 story and 31 Highway 1 checks, no errors; numbers in PROJECT_STATE.md.

## Astra round-2 fixes (A–G), expanded OSM Highway 1 services, and 5-scenario throttled Chrome pass (`feat/one-trip`, Atum World `ae806ce2`) · 28 December 2026

Merged `origin/feat/the-coast-alive` (`5fb0c8aa`, preserving shared parcels in `_detach_road(next_road, next)`), pinned Atum World `ae806ce2`, and fixed all seven review points (A–G), each proved failing on `03d3749b` / `9cbf8d76` before fixing (no visual changes).

- **Engine (`ae806ce2`)**: `onward/road.gd` adds `occupy()` and `trim_to_current()` so eviction never drops a stretch whose `own` box holds the car or walker (promoting the occupied stretch in the 16 m seam band before dropping the other) and scopes `_evict_wait = 2` to incremental/capped roads so native threaded `cross()` passes `tests/run.sh country` (`185 s`) and `streets` (`166 s`) with zero skips; `interface/keep.gd` `aside()` clears `_shut` once the `.aside` backup exists; `journey/trip.gd` adds `urgent_needs()` ordered by urgency.
- **Game (`story.gd`, `journey.gd`)**: `_stage_road_candidate()` and `_open_road()` call `road.trim_to_current(_occupied_points())` before downloading parcels or building a replacement road (Point A); `_process()` and `_wait_stretch()` pass walker + car positions (Point B); missing-stretch saves are set aside via `Keep.aside()`, show a plain-language notice with no stretch IDs or quotes, and resume autosaving after deliberate travel (Point C); `_prepare_town()` opens the next town before detaching shells/road and notifies via `_no_way()` on failure (Point D); `_nearest_interaction()` and `act("use")` suppress a second service at the active `_auto_stop` while keeping unplugging available (Point E); `_step_auto_service()` falls through `urgent_needs()` to the next need when the most urgent has no reachable stop ahead (Point F).
- **OSM Highway 1 service catalogue (`places/bixby/sources/services.py`, `validate_services.gd`, `sources/road/services_overpass.json`, `services_dropped.json`, `game/data/services.json`)**: expanded from 31 to **61 drivable OSM stops** across 10 stretches (charging, fuel, restrooms, cafes, restaurants, markets, lodges/camps, drinking water; invented coastal names, prices aligned with `trip` items/`room_rate`, ODbL 1.0 attribution); **7 off-road candidates** (`169–1,469 m` from nearest lane) dropped by `Parking.turnout()` validation.
- **Verified**: All headless suites under `alarm 110` (`trip` 53 / 4 s, `fort_point` 49 s, `saves` 55 / 64 s, `pull_in` 22 / 31 s, `road_75km` 15 / 93 s including real `molera_cafe_1` food stop `food=83.7 cash=5000->4125`, `road_charger` 7 / 82 s, `streets_solid` 17,533 / 4 s, `story` 132 / 97 s, `story_parcels.py`, `engine.py`; engine `country` 185 s, `streets` 166 s, `page.mjs`, `anka_browser.gd`, `anka_everyday.gd`, `anka_trip.gd` 67, `anka_parking.gd` 60, `anka_underfoot.gd`). Throttled Chrome (`2.0 MB/s`, `126.0 s`, `153.0 MB`, `0` errors): S1 `0.94 s`, S2 `15.11 s`, S3 `15.77 s`, S4 hungry `G` food stop at `Big Sur Valley · Coastline Kitchen 3` (`33.87 s`, `food 15 -> 45.2`, `cash 5000 -> 4775`, rejoined), S5 Big Sur 2 resident → Fort Point (`14.38 s`, `trimmedTo1=true`, `peakBothRoads=2`); `maxStretchesSeen = 2`, `maxCurtain = 15.77 s`, `maxNonCurtainFrame = 66.6 ms`.

## Astra review fixes: safe road jumps, save protection, service stops, and split 75 km tests (`feat/one-trip`, Atum World `9cbf8d76`) · 28 December 2026

Merged `origin/feat/the-coast-alive` (`6586a212` / Atum World `bfb462c6`) into `feat/one-trip`, pinned Atum World `9cbf8d76`, and fixed all 10 findings from Astra's review with red-before-green tests and a throttled (`2.0 MB/s`) Chrome verification pass (no visual changes).

- **Engine (`9cbf8d76`)**: `onward/road.gd` cancels remote `_reader` on explicit `start()`/`fill()`/`bring()` (fixing the P0 `fill()` infinite spin when jumping on the current stretch during neighbour download and the P1 `bring()` callback collision with a paused remote `_reader`), adds `cancel_bring()` for timeout cleanup, and enforces `max_stretches` across explicit jumps (evicting non-current neighbours before fetching in `bring()` and obsolete stretches before `fill()` in `start()`); `streets/driver.gd` `rescue()` safely handles `pull_off`/`parked`/`wait_gap`/`rejoin` with empty `me` while clearing parking and preserving `_park_next_goal`; `tools/play/web/courier.js` keeps raw `whole` until `DecompressionStream` succeeds so invalid deflate falls back with `code: 200`; `Land.compress_vertices` (`false`) and `Road.max_stretches` (`0`) default to neutral opt-in.
- **Game (`places/bixby/game/story.gd`, `journey.gd`, `main.gd`)**: Bixby explicitly opts into `compress_land` and web `max_stretches = 2`; `_wait_stretch()` calls `cancel_bring()` on timeout; save restoration disables stretch fallback (`allow_fallback = false`), protecting missing-stretch saves via `Keep.SHUT` at Dewey St with a player notice; `_detach_road()` + `_free_road()` lets `ride.carry_over()` read intact `net.lanes` before releasing and synchronously freeing the retiring road prior to `_fill_town()` / road extras; autopilot service stops only match capable services (never `charge`/`fuel` for hunger/thirst/rest), pass `_auto_need` into `use_service()` reusing `Trip.consume()` and `Trip.sleep()`/`room_rate()`, decline without stopping when cash is short, and exclude a stop only when the gauge actually rises or charging begins.
- **Tests & Chrome (`2.0 MB/s` throttle, `68.4 s`, `91.4 MB`, `0` errors)**: split 75 km test into `road_75km.gd` (**42 s**) and `road_charger.gd` (**96 s**, one uninterrupted cross-stretch `G` drive from `partington` to `nepenthe_charge_1` with zero teleports/restarts). Throttled Chrome verified all three jump scenarios (`0.92 s` current-stretch `T` during download, `15.02 s` jump to stretch being fetched, `15.72 s` far jump with 2 resident): `maxStretchesSeen = 2`, `maxCurtain = 15.72 s` (`<= 20 s`), `maxNonCurtainFrame = 16.8 ms`. Full headless suites green (`story` 132, `saves` 49, `trip` 51, `fort_point`, `streets_solid` 17,533 walls, `pull_in` 18, `story_parcels.py`, `engine.py`, and engine `circles.py`, `shader_pictures.py`, `page.mjs`, `anka_browser.gd`, `anka_underfoot.gd`, `anka_parking.gd` 60, `anka_trip.gd` 64).

## Merged `feat/to-the-bridge`, seam-free compressed `Land`, 15-stretch recorder, and Chrome `G` pull-in (`feat/one-trip`, Atum World `4156d622`) · 28 December 2026

Merged `origin/feat/to-the-bridge` (`440bd73c` / Atum World `519c7fa2`, Fort Point + Santa Monica kerbside + Astra's transition review) into `feat/one-trip` on both repos, pinned Atum World `4156d622`, and verified all five pre-ship items in Chrome and headless Godot.

- **Seam-free compressed `Land` vertices (`landscape/land.gd`, `onward/stretch.gd`, `tests/anka_underfoot.gd`)**: builds `gl_compatibility` terrain pieces with `Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES` (20 → 12 B/vert, -40% VBO) on a shared quantization grid (`X/Z` anchored to `[0, 257 * cell]` for exact `0.0 m` grid points since `65535 = 255 × 257`; `Y` anchored to `[y0, y0 + 510]` on 2 m steps with bin-center pre-snap for `<= 0.03 mm` ULP seams across piece borders and stretch joins and `<= 3.9 mm` height error; tight `custom_aabb` preserved). Verified with 6 stationary before/after/10× diff pairs at exact hour `10:00` (`far_hill`, `piece_border`, `stretch_join`, `verge`, `cliff`, `steep_bank` in `~/Wanderlust-native/work/neon/compress_compare/`): zero sky seams (`stretch_join` `p99.9 = 2/255`, `>30: 0.00%`); cuts WebGL2 `glBuf` by **`-29.1` to `-60.8 MB`** (`255.5 → 194.7 MB` at `13_point_sur`) and GPU `footprint` by **`-48 MB`** (`1,233 → 1,185 MB`). Combined `dpr=1` peak on the merged `feat/to-the-bridge` page is `2,260 MB` (`1,075` Tab + `1,185` GPU; `+71 MB` boot baseline from `feat/to-the-bridge`'s +56 programs and kerbside scene pushed WASM across the `286.3 → 343.5 MB` grow step at `11_big_sur`).
- **15-stretch recorder (`places/bixby/tools/story_browser_check.mjs --mode road`)**: tours all 15 stretches south→north, aiming via `storyDebug.lookAt()` at McWay Falls (1), named + generic bridges (15), houses (15), and Bixby overlook, plus `little_sur → bixby` crossing & eviction in **`141 s`** (28/28 checks, 0 errors). Tested locally with the recorded 535-program list (not committed): full 15-stretch 110 mph drive achieved **`missed = 0`, `waited = 0`, `errors = 0`**, and **`14/14` joins `<= 100.0 ms`** (`09_partington` dropped `1,933.3 → 66.7 ms`).
- **Assembled 15-stretch page (`places/bixby/tools/story_web.py`)**: defaults to all 15 stretches with content-addressed `parts/`; first download unchanged at **`63.2 MB`** `.br`; total on disk `2,453.8 MB` (`2.29 GiB`: `1,636.7 MB` plain + `817.1 MB` `.br`); later updates touching only `v-*` cost `206.6 MB` plain+`.br` (`63.2 MB` `.br`).
- **Chrome `G` pull-in, charge, and rejoin**: verified at `molera_fuel_1` (`dpr=1`, 0 errors): `drive → approach → pull_off → parked:chg → wait_gap → rejoin → drive`, battery `18.9% → 100%`, frames `16.7 ms` median / `16.8 ms` p95 / `0 > 100 ms` (`max`: `66.6` pull-in, `33.4` charge, `16.8` rejoin).
- **Verified**: `story_parcels.py`, `fort_point.gd`, `saves.gd` (45), `story.gd` (131), `trip.gd` (39), `pull_in.gd` (18), `road_75km.gd` (16), `streets_solid.gd` (17,533 walls), `engine.py`, and engine `circles.py`, `shader_pictures.py`, `page.mjs`, `anka_browser.gd`, `anka_underfoot.gd`.

## Two-stretch cap, piecewise streaming, and smooth 75 km joins (`feat/one-trip`, Atum World `2bcd4b3c`) · 28 December 2026

Pinned Atum World `2bcd4b3c` (`feat/one-trip`, commits `1da6263f`, `01244865`, `4431c7af`, `e6e584f7`, `2bcd4b3c`) to cap browser Highway 1 to at most two live stretches, stream stretch files piecewise straight to GPU with immediate buffer release, and eliminate multi-second join freezes across all 14 joins (no visual changes).

- **Two-stretch cap & piecewise GPU streaming**: `onward/road.gd` caps web to `max_stretches = 2`, evicting the farthest stretch behind and calling `release_memory()` + `queue_free()` with a 2-frame settle before fetching the next; `Stretch.Reader.begin_remote()` streams one big file at a time without MEMFS staging; `courier.js` inflates `land.bin` via worker `DecompressionStream('deflate')`, splits 16-byte ATEX headers off the main thread, and releases `ArrayBuffer`s immediately via `transfer(0)` (`jsHeap` `287 → 111–151 MB`); `footing.gd` replaces the 20–35 MB `ground.y` copy with a sparse `_over` dictionary; `dash.gd` and `chart.gd` apply a 5 cm 2D collinearity prune (`big_sur` `161k → 15k` pts, cutting `~70 MB` GPU + `~50 MB` WASM).
- **4 ms join budgeting & root cause of the `6,166 ms` `13_point_sur` spike**: the `6,166 ms` spike (and `4–6.4 s` stalls) was neither a shader miss nor GC/swap — `road.gd:cross()` called synchronous `one.fill()` when a stretch was still `_hidden`, running un-inlined `Land._make_inline()` lambdas across ~200 remaining pieces. Fixed via `Land.near_complete(1600 m)` + `Town.complete_near(400 m)` + `fill_near(64 m)` + inlined `_PieceBuilder`, worker `land.bin` inflate (`83 → 7–12 ms`), incremental `Network.Loader`, `bed_upload` split, and skipping `road.follow()` on the `did_cross` frame in `story.gd`.
- **Missing shader programs found**: `story_programs.json.xz` (recorded on 3 stretches) is missing **10 waterfall shader programs** triggered at `mcway` (`falls.json` / `water/fall.gd`), causing a `1,933 ms` stall (`missed=10`) at `09_partington` in the 110 mph drive; all other 14 stretches had `missed=0`.
- **Measured (`road_memory.mjs --mode full-road --dpr 1`, 0 errors, `maxStretchesSeen=2`, WASM peak `286.3 MB` full-road / `343.5 MB` 3-join)**:
  - **Memory**: `2,693 → 2,195 MB` peak (`13_point_sur`: `964` Tab + `1,231` GPU, **`-498 MB`** vs prior `dpr=1` run; `final_bixby_evicted` `1,978 MB`, `-271 MB`). Still `195 MB` above the `2.0 GB` target without visual cuts; exact numbers for the unbuilt two-picture ground proposal (`half-res` whole stretch + `full-res` ±300 m Highway 1 OBB saves `-18.8 MB/stretch` avg, `-43.5` to `-47.4 MB` GPU on peak overlaps) are recorded in [docs/story-slice.md](docs/story-slice.md).
  - **Joins**: 55 mph worst frames across all 14 joins **`33.4–83.4 ms`** (`0 > 100 ms`; `10_nepenthe 83.4`, `11_big_sur 83.3`, `12_molera 66.7`, `13_point_sur 50.0`); 110 mph **`33.4–100.0 ms`** on 13/14 joins (`09_partington` `1,933.3 ms` solely from the 10 missing McWay Falls shaders).
  - **Verified**: `trip.gd` (39), `saves.gd` (43), `story.gd` (131), `pull_in.gd` (18), `road_75km.gd` (16), `start.gd`, `crossing.gd`, `engine.py`, and engine `circles.py`, `shader_pictures.py`, `page.mjs`, `anka_browser.gd`, `anka_underfoot.gd`.

## The whole 75 km of Highway 1 in the page (`feat/one-trip`, Atum World `4c1eb321`) · 28 December 2026

Merged `origin/main` (#108 / Atum World #98) into `feat/one-trip` on both repos and brought all 15 built Highway 1 stretches (`plaskett` to `bixby`, 75 km) into the browser page with cached multi-stretch export, content-addressed `parts/`, real road stops with zero double-counting, cross-stretch `G` autopilot charging at Nepenthe, and a lossless terrain buffer cut.

- **Shared `parts/` across versions** (Atum World `4c1eb321`: `tools/play/web/publish.mjs`, `onward/later.gd`, `tests/page.mjs`): each folder and `.pck` parcel under `parts/` gets its own immutable `part-<hash>/` folder mapped in `window.atumParts` (preserving string fallback) so unchanged stretches are never re-sent across versions.
- **Cached 15-stretch export** (`places/bixby/tools/story_web.py`): resolves all contiguous stretches from `data/road.json` via `--stretches`, caches each stretch by SHA-256 (`--cache`, `--pack-stretch`), omits browser-unused `growth.bin` (88 MB), `far.*` (5.8 MB), `town2*` (3.0 MB), and 3,317 out-of-`own` `town/*.glb.bin` sections, and slims+unpacks the remaining 8,608 `town/*.glb.bin` sections for Brotli-9 (`260 → 127.7 MB` wire). All 15 stretches (`s3tc`): `689.1 MB` raw → `620.9 MB` wire (`41.4 MB`/stretch avg; `380.4 MB` DXT5 ground+floor, `127.7 MB` GLBs, `94.7 MB` `land.bin`, `18.1 MB` other).
- **Real stops, zero double-count, cross-stretch `G` + Nepenthe charger** (`data/journey.json`, `journey.gd`, `story.gd`, `story/hud.gd`): `gorda` enters `big_sur` at `plaskett`, `julia-pfeiffer` sits on `mcway`, `bixby` sits on `bixby`; `N` jumps via `road.start()` subtracting persisted `leg_driven_m`; `G` drives north across joins, looks ahead one stretch for services (prioritizing EV `charge` over `fuel`, projecting with `road.height_at()`), and uses `nepenthe_charge_1` across `partington → nepenthe`.
- **Terrain buffer cut & 75 km Chrome benchmark** (`landscape/land.gd`, `places/bixby/tools/road_memory.mjs --mode full-road`): bit-exact vertical `PRIMITIVE_TRIANGLE_STRIP` + per-cell `< water - 3 m` cull + vertex compaction cuts `glBuf` by `-31.8` to `-78.8 MB` (`280.6 → 201.8 MB` on `point_sur+little_sur` overlap, GPU footprint `1,500 → 1,439 MB`). Full 75 km Chrome run (`errors=0`): `dpr=2` `2,071 MB` (`plaskett`) → `3,014 MB` peak (`12_molera` 3-stretch overlap) → `2,478 MB` (`final_bixby_evicted`, zero GPU growth `1,229 → 1,250 MB`); `dpr=1` `1,799 → 2,693 → 2,249 MB` (zero GPU growth `972 → 987 MB`). Goals `< 1.6 GB` and `< 100 ms` across all 14 joins are not yet met (WASM grew to `494.8 MB` during 3-stretch overlaps; worst joins `333–750 ms` on `big_sur`/`molera`). Verified: `trip.gd` (39), `saves.gd` (43), `story.gd` (131), `pull_in.gd` (18), `road_75km.gd` (16), engine `page.mjs`, `circles.py`, `shader_pictures.py`, `anka_trip.gd` (64), `anka_parking.gd` (32), `anka_underfoot.gd`. See [docs/story-slice.md](docs/story-slice.md).

## The car pulls in (`feat/one-trip`, Atum World `3dc99dd2`) · 28 December 2026

Merged Atum World `origin/main` (`12992cb7`, #97) and Wanderlust `origin/feat/the-real-hotel` (`d43d02e7`, #107), then built roadside pull-in and rejoin in the engine and wired `G` service stops into the story (logic only, headless verified).

- **Engine (`3dc99dd2`, `streets/parking.gd`, `driver.gd`, `ride.gd`, `traffic.gd`)**: plain-data roadside stops and automatic kerb-side shoulder turnout search (`Parking.turnout()`), checked against `body_clear`, water, slope, parked cars (`traffic.parked`), and traffic lanes (declines `no_shoulder` rather than stopping in a busy lane). Pull-off and rejoin use a $C^3$-smooth septic transition on a local-origin cubic B-spline with turn signals, TTC gap checks, live `seen()` exposure for passing traffic, and instant manual takeover.
- **Story (`places/bixby/game/journey.gd`, `story.gd`)**: `G` stops when battery or a need drops below autopilot thresholds at the last reachable stop before reserve, announces why in one line, services/charges in the bay, signals and rejoins. Pressing `G` while pulling in refuses that stop and continues without asking again until the next stop.
- **Measured headless**:
  - `tests/anka_parking.gd` (32 checks): RH straight `a_lat=0.95 m/s²`, `j_lat=1.34 m/s³`, `pull=5.17 s`, `0` contacts; LH winding 6%-sloped `a_lat=1.14 m/s²`, `j_lat=2.22 m/s³`, `pull=5.30 s`, `0` contacts.
  - `places/bixby/tests/pull_in.gd` (18 checks, real `point_sur` Highway 1): `1` stop (after refusing stop 1 with `G`), `max_a_lat=1.27 m/s²`, `max_j_lat=2.25 m/s³`, `pull=5.04 s`, `join=4.82 s`, `0` contacts, `14% → 100%` charge.
  - Full suite green: `story.gd`, `trip.gd`, `saves.gd`, `pull_in.gd`, `start.gd`, `crossing.gd`, `engine.py`, engine `circles.py`, `shader_pictures.py`, `anka_parking.gd`, `anka_trip.gd`, `anka_browser.gd`. See [docs/story-slice.md](docs/story-slice.md).

## Fort Point transition review · 28 December 2026

A model street save left its walker off the new map. A headless trip now checks entry, the drive to the fort, exit on foot, a current save, returning from Dewey Street and T jumps without extra pay. Weak references caught a retained road material. A second fixture puts an extra on Bixby and leaves it for Point Sur. A miniature export fixture caught duplicate parked car files. [The handoff](docs/story-slice.md#fort-point-transition-review--28-december-2026) records the scan lifetime and limits of this local review.

## What stands beside the way to breakfast · 28 December 2026

Branch feat/dewey, with main of #108. The streets between the guest room and Bubuey's have [their poles and wires, lamps, signals, stop signs, bus stops, 212 parked cars and the bridge of the I-10](places/bixby/sources/streets/sm/README.md), from the laser survey, the map and the National Bridge Inventory. A car can no longer drive through a trunk, a hedge, a post or a parked car.

**Found on the way.** Stewart Street had a hump of up to 2.8 m under the freeway, because the hole that the laser left there was closed from the freeway's rim. Every third pole, a signal and 125 trunks stood on drawn asphalt: a car that drives the way by itself found it, and they stepped back behind the kerb. The browser made its shaders when the first signal, lamp and parked car came near, up to three
seconds long; they are rehearsed behind the curtain now. And the one long frame that had wandered along the way since the hedges came was a hedge, made whole at once; hedges now grow a little in each frame.

**New in Atum World** (branch `feat/guest-room`, not pinned yet): `tools/kerbside/street.py` with `kerbside/street.gd`, `display/rehearsal.gd`, `streets/signal_cycle.gd`, posts and boxes as walls of `footing.gd`, light shadows and reused whole cars in `lot_cars.gd`.

**Parked cars looked dented and, further off, stood without wheels.** Both came from how Atum World thins a car. A corner in the gap between two doors gave its direction and its dark to the whole door, and beyond some 45 m the engine's own thinning took wheels, glass and lamps. The light copies are made anew and each car has a `plain.glb.bin` beside them, which `tools/story_web.py` now ships.

**Checked.** In Chrome over all 3.27 km at 40 miles an hour: half of all frames within 16.7 ms, the longest 25 ms, none over 33; [the costs](places/bixby/STATE.md). `tests/streets_solid.gd`: 17,533 walls, to Berkeley Street and back without touching one, then five hits each of a car, a signal, a trunk and a hedge. The story's test: 131 checks. The engine's parts `streets`, `things` and `country`, and its vehicle tools. The engine's `picture` and `light` parts were not run.

**Next:** Olympic Boulevard, Ocean Avenue, the California Incline and the coast to Malibu Pier, 22.3 km. [The facts](places/bixby/sources/streets/sm_coast/README.md) are looked up. Open for the owner: is that coast shown as it was before the fire of January 2025?

## Trip review · 28 December 2026

Arriving: the curtain now stays until a place has brought all that is round it and four pictures in a row came in time (`_settled` in `story.gd`, six seconds at most); before, Bush Street's row and parked cars were built in sight of the player (683 and 400 ms). Skipping a road with `N` includes the stops on it: `skip_leaves` in `journey.json` names what is left at least (battery 60 %), by the engine's new `trip.raise_to`; before, one arrived in San Francisco with an empty battery and every gauge red. The browser check now tells the time behind the curtain from the time after it, and no longer counts the warnings of the road it held back itself as errors. The shader list was recorded anew: 502 programs. Astra's review is in (saves, pay on both ways into San Francisco, charging while driving, a parcel overwritten).

Reproduced a lost reserve save, duplicate Fort Point mileage across a stop-list return, a highway revisit that left the car in place, and stop selection during restore. The story now protects an unavailable native stretch and restores the light after mounting the destination. Capturing the ground height instead of the entire shell also released the guest room's 30 meshes at teardown.

Headless Godot passed 131 story, 43 save and 31 trip checks and walked the hotel in two frames. The offline fixtures deliberately use a missing road and this checkout lacks the optional highway scans. Atum World `65780b4c` owns the charging and parcel corrections. The pin and Chrome integration remain with the coordinator. [Scope and return path](docs/story-slice.md#returning-to-a-stop--28-december-2026).

## The trip is alive (`feat/one-trip`, Atum World `c6de133c`) · 28 December 2026

Branch `feat/one-trip` from `origin/feat/the-real-hotel` (`d43d02e7`), engine branch `feat/one-trip` (`c6de133c`, merged with `origin/main` `12992cb7`). Logic only; no visual work or Chrome runs.

- **Engine (`addons/anka_world/journey/trip.gd`)**: pure `RefCounted` module in Basics (zero dependencies, zero place names/currencies). Implements data-driven needs, highway `route_clock`, wallet & distance road pay, EV/fuel range with high-speed penalty, timed charging curve, consumables with capped caffeine decay, sleep & hotel breakfast, free empty-battery rescue, edge-triggered low-need notices, deterministic `simulate_leg()`, and snapshot/restore. Verified on two independent rule sets (coastal EV in USD + invented winter drive in JPY) plus a 100 km assisted low-battery simulation (`tests/anka_trip.gd`, 54 checks; `tests/circles.py` passes).
- **Story (`places/bixby/game/`)**: wired `Trip` into `journey.gd`, `story.gd`, `story/hud.gd`, and `data/journey.json` with exact `src/` rates/prices/restores (Bubuey's meal `+72` food, coffee `+18` water / `-13` comfort / capped `+18` caffeine energy, `$6.00` per 10 mi road pay, hotel sleep + morning breakfast at 775 Bush St, edge-triggered low notices, free `+8%` / `+0.5 h` roadside rescue on empty battery with no gate or speed limit, and idempotent `N` skip-ahead via `applied_legs`).
- **Service stops (`data/services.json`)**: 31 OSM stops (charging, fuel, restrooms) across 9 Highway 1 stretches via `sources/services.py` (ODbL 1.0, invented coastal names), shown on the minimap with plain `E` proximity actions (`Charge here`, `Use restroom`, `Unplug`). `G` automatic off-lane pull-in left out because `streets/driver.gd` only routes/stops on traffic lanes.
- **Saves v2 & `T` stop list (`older.gd`, `hud.gd`, `story.gd`)**: upgrades story v1 saves, imports Malibu v1/v0 and Road v1 envelopes read-only without changing source bytes, politely refuses `v3+` saves (`Keep.NEWER`) without overwriting, and adds `T` showing all 17 stops with `"Start here"` on earned loadable stops.
- **Verified headless**: `tests/story.gd` (123 checks), `tests/trip.gd` (30 checks), `tests/saves.gd` (32 checks), `tests/start.gd`, `tests/crossing.gd`, `engine.py`, and engine `circles.py`, `shader_pictures.py`, `anka_trip.gd` (54 checks), `anka_browser.gd`. See [docs/story-slice.md](docs/story-slice.md).

## Trees, hedges and front gardens on the way to breakfast · 28 December 2026

Branch feat/dewey. The streets between the guest room and Bubuey's have [their trees](places/bixby/sources/streets/sm/README.md): the city's own list says where 928 of them stand and of what kind, the laser survey how high and broad they are, the aerial photograph their colour. 1,531 trees in gardens, shrubs, hedges and garden
walls come from the laser alone, and their kinds are guesses. Asphalt has one colour on both sides of the guest room's square, and 23rd Street and Dewey Street the yellow lines that the photograph shows.

**Found on the way:** the plants round the guest room had looked like flat dark discs, since they were drawn as their own pictures from afar. The engine took the eye in the house's frame for one in the world's. Mended there, with a test in two places.

The asphalt of that square also shone four times too strongly in the sun, because its own light forgot how little a rough surface mirrors; from above it was 1.7 times as bright as the street that goes on from it. And the trees in the islands of 23rd Street and Ocean Park Boulevard had been moved to the kerb.

**New in Atum World** (branch `feat/guest-room`): counted trees, also in islands, and crowns that cover what the laser's cover in `growth.py`, kinds in several shapes and one picture for all leaves in `grow.py`, hedges that come as one drives, `rehearse()` for plants, garden walls on a slope. The game needs an engine with them pinned.

Checked: `tests/story.gd` 126 with that engine and both mains, the engine's parts country, streets and things; the way in Chrome at 40 miles an hour, 16.7 ms a frame. The last drive had no frame over 67 ms. Open: earlier drives had one of 95 to 207 in most pages, at a place that changed; poles and wires, lamps, parked cars, signals, the bridge of the I-10.

## Hotel and highway recovery · 28 December 2026

Reproduced an offline reload overwriting the highway save, a retry taking the next cut, input changing the trip during restore and check-in through the guest room floor. Fixed these in the story and added five assertions. The headless story passed 126 checks. The hotel walk passed twice and the street now stops building if the hotel goes away. [Recovery details](docs/story-slice.md). The matching Atum World change lets a rejected stretch be downloaded again. Refresh the pin before the browser run.

## The trip ends at the real hotel · 28 December 2026

Branch feat/the-real-hotel, engine candidate wip/bush-on-main. Fable's Bush Street and Golden Gate Hotel are the last stop now, in a scene of its own that a page fetches on the way there ([notes](docs/story-slice.md)). Checked: 111 checks of the story headless. Its fronts are still flat paint: Fable is on materials, street and rooms.

## Lighter browser story & Highway 1 memory pass · 28 December 2026

Branch `feat/road-light` (merged `origin/feat/story-sounds` `30511d8a`, pinned Atum World `feat/road-light` `72222feb` based on `main` `3ae16184`). Measured strictly by macOS `footprint -p` at `1280 × 720`, 2× Retina (`dpr=2`) — including the old Three.js game (`src/`) for direct comparison (**2,497 MB** Dewey start, **3,916 MB** after 30 s driving, **4,146 MB** after 60 s driving).

- **Engine (`atum-world` `feat/road-light` `72222feb`)**: GPU-packed full-res S3TC DXT5 ATEX ground/floor with optional `--raw` mode over HTTP `.br` (493 → 123 MB VRAM, keeping `main`'s `_pile` layered scans and WebP fallback); `Scanned` texture caching + `put_bytes()`/`release_raw()` individual channel streaming (eliminates 71 MB `road_scans.pck` in MEMFS and 21 duplicate scan textures); `Growth.open_floor()` skipping 21 MB `growth.bin`; banded `Stretch.picture()` + `consume_staged` MEMFS truncation; `Land` `piece_size=128` and direct `ArrayMesh` in `gl_compatibility` (no `ImporterMesh` shadow copies or dead LOD buffers: `glBuf` -57 to -86 MB) + `close()` cleanup; `Heights.read()` temp buffer clears; `Bodywork` skipping `Lighter` LODs in `gl_compatibility` (-5.8 MB `index.pck`); `Dash.step_budget_ms = 4.0` on web (`DASH` 155–170 ms → 7.8–12.3 ms); `Standing` & `Seated` weakref caches (~56 MB café person VRAM freed on unmount).
- **Story (`feat/road-light`)**: async Highway 1 reload restore behind the initial curtain (re-enabling road saves in `_can_save()`); candidate road staging in `_travel()` keeping previous scene playable on offline/timeout failure with retry; `story/shell.gd` full release of `_packed` and `root` when away; Bubuey's `scans.pck` and `room_light.pck` moved to `parts/` (initial download **53 MB** even with `feat/dewey`'s 1,028 houses); `story_browser_check.mjs` verifies reload, offline+retry, road sound + `ears.settle()`, `insides`, and shader errors; `places/bixby/tools/road_memory.mjs` profiles Tab+GPU `footprint -p`, WASM, JS heap, and WebGL2 resources.
- **Measured (`dpr=2` `footprint -p`)**: Round 1 S3TC cut Highway 1 from **2,760 / 3,244 / 2,756 MB** (stretch 1 / overlap / evicted) to **2,057 / 2,265 / 1,973 MB** (worst frames 50 / 83.3 / 83.4 ms). Round 2 full story (with `feat/dewey` + layered ground + direct `ArrayMesh` `Land`, before `Standing`/`Seated` weakrefs & fresh `programs.json`): Dewey **1,664 MB**, SM 30 s drive **1,664 MB** (591 Tab + 1,073 GPU), Bubuey's **1,843 MB**, Stretch 1 **2,507 MB**, overlap **2,531 MB**, evicted **2,356 MB**. All three Apple Silicon browsers (Chrome, WebKit, Firefox) support S3TC and BC7; 4 `dxt5_*.png` ground stills in `~/Wanderlust-native/work/neon/ground/`.
- **Verified**: `tests/story.gd` (**115 checks**), `start.gd`, `crossing.gd`, `onward.gd`, engine `circles.py`, `shader_pictures.py`, `tests/page.mjs`, `anka_browser.gd`, `engine.py`. **Open**: re-recording `story_programs.json.xz`, final `--shots`, and raw-WebP `before_*.png` stills were blocked at wrap-up by another agent's PID `24553`/`27721` (`bush/all.sh`) holding `/tmp/wanderlust-heavy.lock` for 40+ min. See [docs/story-slice.md](docs/story-slice.md).

## The drive to breakfast on the real streets, heard, and Highway 1 in a tab · 28 December 2026

Branch feat/story-sounds, engine [#96](https://github.com/anka-ventures-labs/atum-world/pull/96). Together: the car, steps and café heard; streets from Dewey Street to Berkeley Street traced off the photograph with 1,028 houses off the laser; three stretches of Highway 1 streamed into the page, whose ground was flat grey in a browser until its scans lay in two layered pictures. Codex Astra reviewed the batch once and put right what broke the story when a download fails or is late. Checked: 105 checks of the story headless; Chrome as in [the slice's notes](docs/story-slice.md). Open: 2.2 to 3 GB of memory, no plants and far hills on Highway 1 in a browser, no saving there.

## The story can be heard · 27 December 2026

Branch feat/story-sounds. The story was silent. Now it has the car, wind and leaves, steps on wood and stone, doors, cars that go by, a gull, and at Bubuey's cups, a till and a fridge, each from its spot. Walls keep the street out, and less so with the door
open. All recordings are Atum World's; new there is `audio/place_sound.gd`, a place's own list of sounds, tried on two invented places. The map in the car is laid once and no longer costs a slow frame.

Checked: `tests/story.gd` 96. Chrome 24 of 24; the new check listens to what leaves the page (car, steps, café). 16.7 ms in the middle and 16.8 at 95% with the car's screen on, 78 MB before one can play, 609 MB in all. Levels are written down from what such things measure (dB(A) at 1 m), not yet judged by ear in the browser.

## The streets to breakfast, traced and built · 28 December 2026

Branch feat/dewey. Between the guest room and Bubuey's the way was flat colour and 1,028 boxes. [Now](places/bixby/docs/streets.webp) five streets have the kerbs, islands, lines and crossings of the public aerial photograph, the ground its colours, and the houses the bodies and roofs
that the laser survey saw. Street, hill and houses stand on one set of heights, those of the same laser: the model at 10 m had made bumps of 4 % in 23rd Street. Where the guest room's square meets the town, kerbs, widths and colours meet at all five streets.

**Decided:** walls, windows, doors and paint are invented in the manner of the place and [said to be](places/bixby/sources/streets/sm/README.md); no sign, number or name. A map's height holds a house down where a tree stands over it. The first balcony on the way stopped Chrome for 1.3 s; its shader is now made behind the curtain.

**New in Atum World** (branch `feat/guest-room`): traced streets, a town's ground in one sheet with its colours, houses of a city from the laser, streets bedded into coarse heights, `fronts.rehearse()`. The game needs an engine with them pinned before this branch can ship.

Checked: `tests/story.gd` 92 with that engine, the engine's parts streets, country and things, and the drive in Chrome at 40 miles an hour: 16.7 ms a frame, the longest 19. Open: trees, hedges, poles and wires, lamps, parked cars, signals, and the bridge of the I-10 over Stewart Street.

## Malibu's evening without the long stops · 28 December 2026

Branch feat/dusk-without-a-stop: Neon's `feat/no-pause` with the engine of #93 and [the list of shaders recorded anew](docs/godot-browser.md#memory). Dusk stops the picture for 143 ms at most instead of 4 s, night for 823 ms instead of 6. Checked: the four native shards, the tour of an evening in Chrome at `2x` on the mini. Open: 114 MB before one can drive, and memory.

## Bubuey's lived in, on a morning in May · 27 December 2026

Branch feat/story. Fable's second pass on the café is in: twelve kinds of plant, three who sit and six who stand, the room in baked light, wear, neighbours, and dishes with [names of our own](places/bixby/sources/venues/sm_bubueys/names.json). The first
morning moved from autumn to late May, since no sun reaches the café's court otherwise, and Dewey Street's light is baked anew for it. An eye opens in the shade there. The car's centre screen shows speed, gear and streets.

The café's white paint had been darkened against a burning out that only desktop pictures of the simple renderer have; the page adds sun and sky before it tones them (`renderer.js` of Atum World). It has its colour again. **Judge light in Chrome**
(`tools/story_browser_check.mjs --shots`, which now also takes the café's own views) or in Forward+. Engine: Atum World #93, merged after one review by Astra, and pinned.

Checked: `tests/story.gd` 92, Chrome 23 of 23, 16.7 ms in the middle, 72 MB before one can play. Open: stepping out of the room for the first time stops the picture for 5 s (Neon has it), and the streets on the way are still boxes (Opus has them).

## Slice 4a: three stretches of Highway 1 in a browser tab · 27 December 2026

Branch `feat/story-road` (pinned to Atum World `feat/road-in-a-tab` `6e188377`, based on `main` `2f56795b`). When the California story reaches Big Sur (`julia-pfeiffer` / `bixby`), it now opens the real three-stretch Highway 1 road (`point_sur` → `little_sur` → `bixby`, northbound) by reusing `onward/road.gd`, `onward/stretch.gd`, and `main.gd`'s `place.json` look setup, keeping the same Model Y, needs, money, HUD, and saves.

- **Threadless road streaming & disposable staging (Atum World `6e188377`)**: `Stretch.Reader` reads approaching stretches one small step per frame; `road.gd` stages bounded manifest files via `later.gd` into a disposable temp folder outside `user://` (no PCK per stretch) and truncates/deletes them on `_leave()` and `_exit_tree()`; `town.gd` streams only nearby `.glb.bin` sections on demand (1/frame) and cancels far ones; `land.gd` builds 2 pieces/frame inline on web. Native threaded paths are unchanged.
- **Café & distant streets moved to `parts/`**: moved Bubuey's crowd (`lookout.pck`, 6.0 MB), Bubuey's plants (`plants.pck`, 1.1 MB), 365 Santa Monica town sections beyond 180 m of Dewey Street (8.5 MB), the 15 S3TC-packed Big Sur scans (`road_scans.pck`, 71.6 MB; 720 → 90 MB VRAM), and all 3 Big Sur stretches to `parts/`. Initial download dropped from 70.4 MB to **53.6 MB** Brotli; time to Card 1 dropped to **3.61–3.78 s** (2×).
- **Spreading `story/shell.gd near()`**: separated `root` mount, `outside` mount, and post-eviction `root` re-instantiation across separate frames in browser play (1 venue step/frame), without touching `sm_dewey*.gd` or `sm_bubueys.gd`.
- **Measurements (`story_browser_check.mjs --mode road`, M2 mini Chrome 2×, `story_programs.json.xz` 372 programs / 94 KB, 0 errors, `ahead` 242 taken / 0 missed)**:
  - Raw uncompressed ground+floor VRAM per stretch (untouched): `point_sur` ~235 MB, `little_sur` ~144 MB, `bixby` ~114 MB.
  - Frames across all 3 stretches and both crossings: median **16.7 ms**, p95 **16.8–33.4 ms**, worst **100.1 ms** (1× crossing worst **66.7 ms**).
  - Memory (`footprint -p` Tab / GPU): Stretch 1 (`point_sur`) **1,199 / 1,568 MB** (2,767 MB) → Stretch 2 overlap **1,244 / 1,864 MB** (3,108 MB) → Stretch 3 crossing (`point_sur` evicted) **1,341 / 1,637 MB** (2,978 MB) → Stretch 3 evicted (`bixby` alone) **1,353 / 1,364 MB** (2,717 MB — below Stretch 1).
- **Tests**: full 2× `--mode story` (22/22 checks, 0 errors) and `--mode road` (9/9 checks, 0 errors) pass; native `story.gd` (92 checks), `start.gd`, `crossing.gd`, `onward.gd`, `onward.gd -- saved`, and engine `circles.py` / `page.mjs` / `anka_browser.gd` all pass.

## Quick story start and smooth first looks in a browser · 27 December 2026

Branch feat/story-road (pinned to Atum World `feat/titles` `cc20e87c`). The story's web export had been shipping an empty `programs.json`, building Model Y's lighter LOD meshes on the CPU at boot, and compiling cabin/mirror/street shaders synchronously when getting into the car and pulling out. Recorded `places/bixby/tools/story_programs.json.xz` (318 programs across 1× and 2× densities, 71 KB compressed), wired `display/ahead.gd` (`early`, `drive`, `bubueys`, `sf`), pre-built Model Y lighter meshes in `story_web.py` (with `reflection_count=2` and zero-copy `FS.createDataFile`), capped initial web town fill to 160 m, and warmed up the first looks (from the wheel with its three mirrors, inside the room, and out of the door) behind the opening curtain before Card 1 opens.

Measured on the M2 Mac mini in headless Chrome (`story_browser_check.mjs --mode story`, cold profile, 70.4 MB before start): time to Card 1 dropped to **4.47 s (1×)** and **4.37 s (2×)** (from 14.5 s / 10.9 s); room, door, forecourt and boarding worst frame dropped to **33 ms (1×)** and **50 ms (2×)** (from 1.1–1.2 s); first 32 s drive worst frame dropped to **117 ms (1×)** and **150 ms (2×)** (from 1.2–4.1 s), with `ahead` reporting `248/0/0/0` (1×) and `300/0/0/1` (2×) `taken/waited/hurried/missed`, 250–290 MB page RSS and 124–135 MB GPU RSS. `tests/story.gd`: 92/92 checks pass.

## From bed to breakfast without a cut · 27 December 2026

Branch feat/story. The guest room and its bend of Dewey Street stand at their true place in [the real streets](places/bixby/sources/streets/sm/README.md), turned by the 32 degrees that the house has to the compass. One wakes, opens the
door, gets into the car on the forecourt and drives the 3.7 km to Berkeley Street. `G` lets the car do it. The model street is gone. A place is drawn only within 420 m, so the room and the café are never in memory together.

The town has a hole of 150 m square there, and its ground follows the same laser survey round it. New in Atum World for that: `holes`, `footing.places`, `heights` for a level place, floors that stand turned, plain colours as light as real ones.
Fine stripes on open ground at a low sun came from too little shadow bias. The browser's copy now has its shaders turned for the simple renderer, without which sky, car and leaves were too dark in the story.

## The road from Dewey Street to breakfast · 27 December 2026

Branch feat/story. [3.5 km of real streets](places/bixby/sources/streets/sm/README.md) on real ground: up 23rd Street from 15 m to 45, along Ocean Park Boulevard, 28th, Stewart, Nebraska and Berkeley Street, with 1,053 houses of which the
map knows the height of 1,027. The car drove itself from the café to the bend of Dewey Street in 438 s, 3,695 m, without a stop that lasted. Bubuey's stands in it at its true height. Streets come and go with the driver.

Everything there is still plain: boxes for houses, no trees, no signals, and the freeway's bridge over Stewart Street is missing. New in Atum World for it, and tried on two invented quarters: `tools/streets/ways.py` and `strip.py`, yards
flush with the street, ground filled under roofs and made level under a place. The 2 m survey of 2016 takes some halls for ground, so the smoother model at 10 m is used.

## Breakfast at the real Bubuey's · 27 December 2026

Branch feat/story. The café that Fable built from the laser survey, the county's outlines and the café's own photographs stands in the story on its real block. [A scene now has streets of its own](docs/story-slice.md#a-scene-has-streets-of-its-own): the car
comes along, the map and the ground change, and a place says itself where its door and counter are. The model café is gone. Played through in Chrome, room to hotel.

It still reads as a clean model. A second pass on light, wear, plants and people is in work, and so is the room on Dewey Street. The road between the two is not built: `N` goes there.

## No shader pause at dusk, night, rain or on foot · 27 December 2026

Branch `feat/no-pause`, pinning Atum World candidate `3653abdd` (`feat/no-pause`). Profiling `TOUR=evening` (`PROFILE=1 GL=1`) showed `gl.linkProgram -> getProgramParameter` took 21.4 s of 38 s across 458 relinked shaders even with Chrome's `primed`/`again` pass, while no GDScript function exceeded 100 ms. `ahead.js` removes `primed`/`again`, filters the v2 `programs.json` by active screen density (`dpr <= 1` vs `dpr > 1`), stores standby occasions in compact typed arrays, compiles occasions (`dark`, `rain`, `foot`, `foot_dark`, `foot_rain`) on `atumAhead.soon()`, and frees unclaimed programs on `atumAhead.over()`. The game-side coordinator is extracted to `addons/anka_world/display/ahead.gd` (tested headless across two settings in `tests/anka_browser.gd`), holding only sky state (never delaying player view changes), while `main.gd` supplies only Malibu's rules. Spreading `visitors.set_down`, `gathering.set_down`, `crossers.prepare`, and `beachgoers.setup` across frames (~10 ms budget when `gently` is set) cut `STOOD morning` from 409 ms to **229 ms** at `2x` (**150 ms** at `1x`). After merging `#103`, `TOUR=evening` at `2x` reports dusk 130 ms, night 503 ms (single first-draw PSO/FBO frame), rain by night 381 ms, rain by day 116 ms, behind 69 ms, on foot 97 ms (`waited: 0, hurried: 0, missed: 2` of 1,290); 30 s morning memory is **2,907 MB** pre-GC / **2,882 MB** post-GC; WebKit `KEYS=g`, engine checks, and all four native shards pass. See [docs/godot-browser.md](docs/godot-browser.md#memory).

## A highway that flows, and no limit but the car's · 27 December 2026

Branch feat/less-memory. The owner met too many red lights and asked whether the speed is throttled. Both were so. [The lights are out](docs/godot-signals.md): real ones, but not wanted. The car by itself drove 45 mph and by
hand no more than 34 once somebody was hungry, thirsty or in need of a stop: now 70, and up to the car's own 155 whatever the driver needs. `godot/tests/lights.gd` drives 2,150 m through traffic without being held up.

The suite had failed in all four parts with the memory build: the road deleted its walls and posts from the route it had been given, which a second game then missed. It does that in a browser only now, where there is one road.
At 20:07 the Mac mini ran out of memory and restarted, since agents had each run something large. `~/Wanderlust-native/tools/heavy.sh` lets one of them run at a time. Engine: Atum World #92, merged and pinned.

## A browser that takes 2.7 GB instead of 4.6 · 27 December 2026

Branch feat/less-memory. The owner said that the game takes too much memory. Neon measured where it goes and cut it in five steps, [each with its number](docs/godot-browser.md#memory). Reviewed by hand before it went in: one patch would have taken out the mending of the clicks again, and the largest saving had thrown away the shaders of dusk and night, which no drive of 30 s in the morning shows. A new run, `TOUR=evening`, does: the page that was live stood still for 18 s when dusk came. Now 5.7, and that is the next thing to mend.

## The older game's screen, and a plan for the whole trip · 27 December 2026

The owner found the older browser game better to look at. Side by side the difference was on the glass: it had a map, a speedometer, a guide with photographs, a status bar and one hand in the type. [The Godot game has them again](docs/godot-interface.md), as Atum World's own panels (`addons/anka_world/interface/`), drawn and not HTML, which the starter uses too. The map comes from the game's own houses, road and shore and from OpenStreetMap, and fetches nothing while one plays. Five of the older guide's 56 stories fit these three kilometres, with free photographs credited on the card. Key hints show for the first twenty seconds and are then behind a button. `godot/tests/panels.gd` holds that nothing lies on anything else.

[The plan from Dewey Street to 775 Bush Street](docs/end-to-end.md) was written by Fable and corrected once by Astra, who read the engine's code and changed the first slice: the whole story with labelled cuts comes first, and no road is generated before one real stretch has run in a browser tab. Verdict BUILD.

The page grew by half a megabyte to 414 MB, 89 of them before the game begins. The suite passes in all four parts, and the taped drive has no click between its first sample and its last.

The first page with them drew at 50 ms a frame where the one before it drew at 33. Runs one after another could not tell, since other work shared the machine. `SWAP=Tab` in `godot/tests/browser/try.mjs` now hides and shows them every five seconds within one run. The map drew each street by itself and the way anew eight times a second. Mended in the engine: 33 ms with the panels and 33 without.

Engine: Atum World #90 and #91, merged, `9c0c8444`.

Measured on the owner's MacBook in Chrome with the batch before, the sound and the quick start: driving at 33 ms a frame, the curtain opens after 32 s, 19 s of those without movement while the game sets itself up, 365 MB unpacked.

## Where the trip begins: Dewey Street · 27 December 2026

Branch feat/dewey, in Atum World feat/guest-room. The first place of the story: the guest room where one wakes at 8:06, its porch, and 130 m of the street.

- **The room is measured from pictures, not invented.** The owner asked for the pictures its host has published as the reference. Their cameras were solved and everything measured by known objects. None of them is in Git or in the game. [Which part from which picture](places/bixby/sources/venues/sm_dewey/README.md).
- **The street is surveyed:** heights, roofs, poles and crowns from a laser, kerbs and paint traced over an aerial photograph, checked by laying them over it.
- **All light is baked,** indoors for sky and lamps, outdoors for three hours of the day, since a browser has no room for shadow maps. The moving car throws a reckoned shadow.
- **Shared:** guest-room furniture and fallen cloth, cycle lanes, posts, poles, plain houses and what hangs on them, all in Atum World with tests in a second, invented place.
- **A fault found on the way:** the pinned engine's leaves do not work in the browser's renderer. Its main has the cure.

## No clicks, and a car that answers · 27 December 2026

Branch feat/dewey-to-sf, Atum World #89, merged and pinned. The owner heard clicking, liked the older game's steering better, and asked for the whole trip: Dewey Street, Bubuey's, Highway 1, the Golden Gate Hotel.

- **Clicking had three makers:** sound that broke off with late pictures, loops' seams, cracks in recordings. [How it was found](docs/godot-sound.md#clicking-december-2026).
- **The car had waited for the drawn hands.** It answers in 83 ms again instead of 250. [Table](docs/godot-motion-feel.md#the-car-answers-the-key-again--27-december-2026).
- **The sweep every 90 minutes is on again,** with the whole trip as its aim.
- Under way: a plan for the whole trip (Fable), and the browser's memory (Neon).

## Rings on the road, and the rest of the review · 27 December 2026

Branch feat/browser-picture, in Atum World fix/browser-picture. The owner drove toward the low sun, saw wavy rings on the road and asked for everything on [the open list](docs/review-browser.md).

- **The rings were a real fault:** the road is stored upside down, and in the browser's renderer such a surface shades itself. My test drives all had the sun behind them.
- **Three more faults showed once browser and full game lay side by side at the owner's pixels:** a flat grey sky, black poles and lamp posts, a violet shade under the car. All mended, in [Atum World](docs/godot-browser.md#what-was-wrong-and-why).
- **A test now compares eight views** with the full renderer (`godot/tests/browser/pictures.py`), toward the sun as well.
- **A new trip asks where to go,** and so does T. A number sends the car there. The stop in front of the studio is called by the studio's name.
- **People on the beach, the pier and at the crossings come a little later** in a browser, as one parcel. What lies more than 2.6 km behind is let go again.
- **Saving goes through Atum World's `keep.gd`.** Trips from before still open.
- **An update no longer disturbs whoever is playing:** each version has a folder of its own.
- **One break of the line while loading had meant no game.** Found by the first test on a bad line. Now the game comes in pieces that go on where they stopped.
- **The black ceiling was in the full game as well:** my own colour for a lining, darker than any real black.
- **The picture test had passed on the page with the rings.** Only trying it there showed that. It has a measure for thin lines now, and spoils its own pictures in four ways to prove itself.
- **Astra said hold,** with twelve findings, three of them blocking. All repaired, each with a test where one is possible. I laid unusable trips aside instead of locking their slot, as it had proposed, because a locked slot would no longer save the new trip.
- **My mistake with the owner's link:** for a quarter of an hour the MacBook's page led to a game that had not fully arrived. The game now goes first and the page that leads to it last.
- Checked: all five engine parts, all four native parts, eight views, a drive in Chrome, Safari's engine and Firefox, one over a line cut five times, a whole trip. No shader came late in Chrome or Safari's engine.

## What the owner saw in the browser · 27 December 2026

Branch feat/browser-lighter, in Atum World fix/browser-tones. [Both faults](docs/godot-browser.md#what-was-wrong-and-why) are Godot's own, mended on our side.

- **Trees lay stretched across the road,** always the same ones. Their tone was read as how far they sway.
- **Far cars were all white** until one was near. The mark for paint was lost on the way to the graphics card.
- **My tests had measured speed, sound and errors and looked at six standing views.** Now a drive also gives a sheet with a picture every five seconds (`records/workshop/web/sheet.sh`).
- `localhost` is no link for anybody else. The page is on the tailnet from both Macs.
- **Astra then reviewed all of the game,** and [its findings](docs/review-browser.md) are kept with what became of each. Repaired here:
  - Shift and 1 to 6 went somewhere else by starting a new trip, and the next save wrote over the old one. Now only the place changes.
  - A purchase could wait 12 s for its save, and one broken file lost the trip. Now it is saved within a second or so, the trip before is kept too, and the newest that can be read comes back. A browser that keeps nothing says so.
  - A page out of sight went on driving. Now it saves, stops and is silent.
  - People and sound went on behind the curtain, and two keys worked there.
  - The car driving by itself never tired, and photographs were saved where no browser shows them.
  - 13 MB of music came although nobody had switched it on.
- **In a browser "?" and Shift with a number did nothing at all.** Browsers call those keys "?" and "$". A new test that plays a trip in Chrome (`godot/tests/browser/keep.mjs`) found it, and that the list of keys on the pause was squeezed into a strip.
- The secret scan took the checksum of `keys.gd` for a key. `.gitleaks.toml` now leaves out the game's list of checksums, as it does for the other places.
- **`keeping`** tests the trip. Writing it found that the older copies were not tried newest first, and `late_road` that my own repair had left the curtain open.

## Malibu in Chrome looks like the full game · 27 December 2026

Branch feat/browser-build, in Atum World feat/browser. Work in progress, pushed to be safe. [Where it stands](docs/godot-browser.md).

- **The picture is right:** colours, sun, ground, parked cars and trees now match the full renderer closely.
- **33 ms a frame instead of 50,** 135 MB before the game begins instead of 257.
- **Shaders are made while the files travel.** They had frozen a first visit for about a minute, and a drive for up to six seconds.
- **106 MB before the game begins,** since the ground comes along the road as well. How high it lies is written down when the page is built, for the stones and people that stand on it.
- **Two waits taken out:** the page copied each picture once more, and the game asked 170 times a frame for files that were not there.
- **On the owner's MacBook** it runs in Chrome at 33 ms. There a Retina window was filled only in part: the engine's helper had set its own size. Repaired in Atum World.
- **Sound** was silent in a browser until the game's own mixer was switched on there.
- **Astra's review found twelve faults, seven of them serious,** and all are repaired. The worst: a car could drive on and save its trip behind the closed curtain. Now the whole world waits until the road near the player is there, at the start, after a jump and on the way (`late_road`).
- **Safari's engine stood still for up to six seconds** on the MacBook, on a page that did well in Chrome. It waits a tenth of a second for each shader that comes too late, and 46 that only the mirrors draw were not on the list. Now the list has 2,003, in the order in which a drive needs them.
- **Astra's second look found six more,** two of them serious: closing the game behind the curtain still saved the trip, and a lost picture could leave a list that never lets the game begin. Repaired. The page now says itself when the curtain opens, so the test need not guess.
- **The native suite found three faults of these changes,** a loader that was never freed among them. Repaired, all four parts pass.

## The whole of Malibu in a browser, a first test · 27 December 2026

Branch feat/browser-build, in Atum World feat/browser. [What it showed](docs/godot-browser.md).

- **It starts and can be sat in,** though nothing was ever made for the simple renderer: 20 frames a second in Chrome on the mini.
- **Lower quality made it no faster.** So thinning out the picture is not the way. Drawing like things at once may be.
- **The lag that the owner felt was distance** and our own tests on the same graphics card, not the game.
- Pictures only of the start. Nothing is merged.

## Malibu's hedges and front walls · 27 December 2026

Branch feat/hedges, the engine's half is Atum World #85. The solid green boards before the beach houses are gone. [Real hedges and walls](docs/godot-hedges.md), measured every half metre, stand there now.

- **98 of 158 pieces were called hedges, and many were the rim of a tree.** The old reader collected cells and joined them. The new one follows the street and asks what stands beside it.
- **A clipped hedge looks like a roof to a laser.** Only the infrared photograph tells them apart.
- **Laid over the photograph of January 2025, a hundred metres to a row,** seven pictures showed every mistake that no count had shown.
- **An invented garage opened onto a real hedge.** The game's new test found it. Houses get none there now, for any game that uses the engine.
- **Two of my test's complaints were wrong:** a hedge hangs over the slope of one kerb in reality too, and the car park's box is larger than its ground.
- **Reused:** the trees' leaves shader and grower, their reading of green, the kerbs' list of ways in.
- **Skipped:** holes and brown spots in long hedges, the hill side. No second pair of eyes has looked at this batch: the owner asked to pause before Astra's review.

- **What else was only here:** the reversing camera, now `vehicles/rear_camera.gd` in Atum World and used from there. [What stays and why](docs/atum-world.md#what-moved-and-what-is-still-only-here--23-december-2026).

**Verified:** the engine's five test parts, the whole native suite in its four parts, [pictures](docs/godot-hedges.md). Not measured: the cost of a frame.

**Paused here at the owner's wish.** The sweep every 90 minutes is switched off.

## Malibu's kerbs · 27 December 2026

Branch feat/kerbs. The engine's half is Atum World #84, merged as 1c85541d and pinned here. Sandy slabs with invented red bits lay beside the highway. [Real kerbs](docs/godot-kerbs.md) are there now, with gutters, ramps, worn paint and yellow bumps.

- **A person finds, a tool measures.** Red paint 15 cm broad is two pixels. A program that looks for it finds roofs and tail lamps too. So the runs were marked by eye on a straightened picture, and the tool finds their ends, says how worn they are and refuses those that it cannot see: twelve of mine.
- **The kerb told on the yards.** Nineteen had their way in at a guess, one of them behind a wall of red paint. All moved.
- **The road's paint lay over the gutter** in the air by a few centimetres, at crossings and stop lines. The new test asked every metre and found it.
- **A thousand old slabs stayed** at first, because the tool measured their box askew, and shone through as sand. Only a picture showed it. The build says now how many it took.
- **A slope of four centimetres is a jolt at 144 frames a second.** One does not walk up the face of a kerb, one steps. The height at its foot is that of its top.
- **A test passed because the file was missing in its copy** of the game. The list of what tests get to see is in `check.mjs`.
- **Reused:** `worn.py` for the photograph, the car park's concrete, `lot.gd`'s way of being ground.
- **Astra held both halves, with seven findings, all right and all repaired.** A trip saved in an entrance that has moved was stuck in a wall. People walked five centimetres above the ways in, because the yard still answered for ground that the kerb draws. A car jumped ten centimetres where a kerb ends. Cars were parked before garages. The paint reader took a yellow neighbour for a red run, the ends of a kerb were closed with a board, and bumps stuck out of a narrow pavement. My tests had left out just those places: the first and last metres, the first entrance, and trips saved before. They go across them now. A second look found a gap of nine centimetres between a kerb and the car park, in which a car still dropped, and a mark that took in the run next to it. Both repaired; four marks were set again by the photograph.
- **Skipped:** drains, pavements that change their breadth, bumps read off a picture.

## Lights, lamps and people who cross in Malibu · 27 December 2026

Branch feat/signals, the engine's half has the same name. Three painted crossings that nobody used, toy lamps and a hanging light that did nothing are gone. [Twelve real masts, 92 lamps, lights that change and people who cross](docs/godot-signals.md) are there.

- **A shadow is a drawing.** From straight above a mast is a dot, but its shadow shows arms, lamp and height, and its direction the hour. With Caltrans' own plans that gives sizes to the centimetre.
- **The car drove 85 mph by itself where 45 are painted on the road.** It drives 45 now. So do trips saved with 85, which was never anybody's choice as far as one can tell.
- **It crept through its first red light:** what frees a stuck car took waiting for being stuck.
- **A light treated like a standing car made drivers crawl up to it.** They brake evenly towards the line now, half a second early.
- **Two lamps stood oddly close at 16,605 m.** The photograph had one there. The list was wrong.
- **People slid** until their steps were taken with the way that they go. The foot on the ground now stays within a few centimetres.
- **Reused:** Hanoi's `roadside/lamps.gd` from its draft, byte for byte, and six visitors of the lookout.
- **A light is only as good as its worst driver.** Astra held both halves, with eight findings, all right and all repaired. The assisted car went over red from the shoulder and at 85 mph, a car that had stopped beyond its line drove into somebody, one parked car kept a walker and all traffic standing for ever, and people walked through masts and the player. My test had left out the first second of red and looked only at the middle of the way. It asks from every distance now, and each of the repairs was taken out once to see that a test notices. A second look found four more, in the repairs themselves: somebody turned to and fro before a player at the far kerb and kept all at red, walked into a car that stood on the one crossing that lies aslant, a car hit from behind was pushed through them, and above 85 mph the driver gave up braking half way. These are repaired and tested as well, with the reviewer's own scripts and new cases; there was no third look.
- **Look at the longest frame, not only at the middle one.** People who cross cost 0.06 ms, and once 60 when the first came. They are read while the game loads now.
- **Skipped:** street names on the arms, side streets that ask for green, turning phases.

**Verified:** the engine's five test parts and its check on #83, the whole native suite in its four parts with `lights` new, [pictures and costs](records/runs/engines/signals/README.md).

## The real surface of Malibu's highway · 26 December 2026

Branch feat/real-road, the engine's half is Atum World's feat/worn-road. One scan of asphalt with one crack in it lay on four kilometres of road. Now [the road has its own patches, dark lanes and words](docs/godot-road-surface.md).

- **The finest free picture was taken after a fire.** NOAA flew the coast on 28 January 2025 at 7.4 cm a pixel. The yearly surveys have 30 and 60. Only the grey of the tar is kept from it.
- **A plan from an older picture was wrong in many places:** zigzag bars that are not there, a crossing that has been built since, dashes out of step, no words at all.
- **The photograph lies up to 1.8 m beside the road,** and not everywhere alike. The tool finds the painted lines and moves it under them, and refuses a stretch where it finds none.
- **Mirrored at first:** in the tool left is the left of who drives, and in my strips up was the hill. A test holds one patch and one trench to their side now.
- **All tones hang together.** With lanes twice as light the car park looked dark, then too pale by eye. Lanes, paint, pavement and car park have the ratios of the photograph now: the car park 1.45 times the lanes.
- **Rain showed what sunshine hid:** the wet road looked like ice, and trees beyond a hundred metres stood black in white mist. The first has the engine's rain now. The second was a shader with its own air that nobody had turned on; it had made far trees too dark in all weathers since they were planted.
- **Read a log's date before its result.** "All four parts passed" was the log of the run before. The new one was still going, and had been going while the costs were measured. Both were done again.
- **Skipped:** kerbs and entrances from the same photograph, a signal at the new crossing, puddles where the real road holds water.

Astra reviewed both halves and held them: eight findings, all right and all repaired. A car was parked on the crossing that is newer than the photograph of the cars, and another beside a second one. A photograph with no road in it made a black sheet that called itself fully seen, one with no lines was moved under them all the same, and a slanting gap between sheets was filled as if it were a hair. The script read single pixels where the shader reads between them. Three numbers in the notes and one credit were wrong.

**Verified:** the five test parts of the engine, whose #82 is merged with its check passed; the whole native suite in its four parts, with `road_surface` new and the crossings in `highway`; the beach row and the pier's car park come out of the changed tools byte for byte as before; [pictures and costs](records/runs/engines/road/README.md).

## The yards before Malibu's shops · 26 December 2026

Branch feat/shop-yards, the engine's half has the same name. Shops stood in bushes and behind the browser game's fences where the photograph has car parks. [31 yards with 33 entrances and 142 stalls](docs/godot-yards.md) now.

- **Drawn roughly, fitted by a tool.** A few corners for each, over its house and into the hill. The tool cuts out what stands there, and laying the result over the photograph shows at once what is wrong.
- **The cars at the kerb knew where the entrances are not.** A third of those guessed from above would have been parked over.
- **Tar that was not there:** all the asphalt of the street was one mesh of 1.8 km, and how far away it is counts from its middle. In the first yards the hill lay bare under the painted stalls. The engine cuts such ground into squares now.
- **Too light by eye:** the tar was as light as in the car park across the road, and the photograph says two thirds of that. Each yard has its own tone from it.
- **Poles went, wires stayed.** What the browser put into the yards is taken out by what it is, and a pole that carries wires stays.
- **A test that drives in** found five entrances with a tree or a parked car right behind them. The tool says so itself now.
- **Skipped:** a lowered kerb, yards behind the houses, slopes, wheel stops and bins.

Astra reviewed both halves and held them: eight findings, all right and all repaired. One could walk through the poles, which nobody had reached before. They are solid now where a yard begins behind them, street lamps included, and one passes in front of them on the pavement; two older tests had to learn that. On the inside of a sharp bend stalls lay on each other. An entrance could be paved through a tree or a house. One parked car stood with its nose in the low wall. A street whose yards are all built over crashed the tool. And asking for each car on the road whether something is in its way took three times as long as before; now it takes as long, 11.6 µs where it was 11.2.

**Verified:** the five test parts of the engine; the whole native suite in its four parts, with `yards` new; the car park beside the pier and the beach row come out of the changed tools byte for byte as before; [pictures and costs](records/runs/engines/yards/README.md).

## Lit shops on Malibu's highway · 26 December 2026

Branch feat/lit-shops, the engine's half has the same name. The shops on the hill side were walls with windows and nothing else, and by night a lit window left the pavement before it dark. [Names, shop windows and their light](docs/godot-hillside.md#shops).

- **Shops had been drawn as homes,** with curtains: a room has to be deeper than 7 m to be a shop. Theirs is 9 m now, with shelves in most.
- **Names:** 24 invented ones, by six free fonts. The tool that lays out the houses can keep a name from hanging twice in sight of itself. It read 40 m far, and here one sees along the road, so it takes that number from the place now: 169 m is the nearest pair.
- **Which windows are lit** is decided in a shader by dice, and the lamps have to throw the same. The same formula in the script gave another answer in one window of ten. A camera that looks at every window once told, and which rounding the graphics compiler uses. 422 of 426 agree now.
- **Too faint by the book:** light worked out from the brightness of the drawn window was hardly to be seen. A picture shows a lit shop some ten times as bright as the road, and really it is a hundred. The lamps are six times as strong as the windows look.
- **A test that asks more:** with a third kind of house in it, the same camera showed that Malibu's homes threw 2.7 times what their windows show. They have one lamp under the ceiling, and the corners are dim.
- **Skipped:** yards and car parks, goods in the shops (Atum World has no pictures of them yet), shadows of those lamps.

Astra reviewed both halves and let them pass with nine findings, all repaired: two lit shops beside lower houses had no lamp, lamps were made all day after the first night, those of set-back doors stood before the glass, dark storeys and shops with goods would have thrown the wrong light elsewhere, the tests did not go through the game's own call, and an invented florist had the name of a real housing development in Malibu.

**Verified:** the five test parts of the engine, whose #80 is merged with its check passed; the whole native suite in its four parts, with the shops new in `hillside`; `flashes_views.gd` before a screen, which asks for the drawn names as well; the beach row comes out of the changed tool byte for byte as before; [pictures and costs](records/runs/engines/shops/README.md). The final build differs from the tested one in one line of the engine's change log. Played by nobody yet.

## Malibu's real trees · 26 December 2026

Branch feat/real-trees, the engine's half is feat/surveyed-trees. [13,296 surveyed trees](docs/godot-trees.md) stand in the place of 44,000 cards of leaves and 651 palms that the browser game had dealt out by lot.

- **The ready-made sheet of heights was wrong at the foot of the bluff:** trees of twenty metres that are earth, all along the road. It is from 2016, a point every two metres, over a ground of its own that is smoothed. The points of 2023 themselves, each measured from the ground right below, take two and a half minutes for four kilometres.
- **Too bright, then too yellow.** The aerial photograph is hazy and stretched, and so were the greens taken from it. The next ones came off photographs of sunlit leaves and glowed. The highway in the same photograph is asphalt, whose brightness is known, and the deepest shadows show how much of the picture is air: between the two a crown reflects some 4% of the light, half of what had been believed.
- **Eight thousand trees that were none.** To find trees in hedges, the tool looks beside the highest ones as well, and counted the rims of single crowns. In Malibu it had looked right. An invented tree alone on a lawn told, and the review found the broad ones that were left. Over the photograph each circle lies on one crown now.
- **A black picture** and frames that timed out came from a full memory, not from the trees: the same without them.
- **Two of five test parts of the engine had said nothing.** They skip themselves where a tool is not installed, and end well. The script that starts them here says so now.
- **A green flash on the hill** in one picture of dozens. Neither the trees nor the shader that was suspected first: with the clock stopped and one material after the other hidden, it was the bush cards that the game has had since the beginning, asked for their colour outside themselves. The former game does it 5 times in 360 moments from six places, this one not in 660. The cure is Atum World's #79 as well.
- **Skipped:** bushes and hedges below 3.2 m, burned and dead trees, signs and yards.

Astra reviewed both halves and held them: seven findings, all of them right. The weightiest: heights jumped by up to six metres where two squares of the survey meet and little ground was seen, one broad crown was seven trees and a level hedge one, trees of the browser stood in surveyed ones at the back of the hill, fifteen trees stood in houses up there, and a thousand on no ground at all. All are repaired, each with a test.
The native suite found one more: a real tree stood in the way from the player's parked car to their door.

**Verified:** the native suite in its four parts on the final build. All passed but `trees`, whose newest question was wrong: it wanted whoever saved in a trunk to go on beside it also up the hill, where nobody ever walked and one is rightly put beside the car. It asks that of the 14 trunks where people walk now, and passes (within 3.5 m).
`roadside.mjs` finds 13,296 trees on drawn ground, 1,046 of them solid. `flashes_views.gd` passes. Frames cost at most 1.1 ms more than before. Atum World's #78 and #79 are merged, their checks passed, and the pin is their merge (eb6be1b5). **Not done:** driven by a person, or timed on another computer.

## The real houses on Malibu's hill side · 26 December 2026

Branch feat/hill-side, the engine's half is its #77. The long, repeated blocks on the inland side of the drive were the weakest thing one saw there. [202 measured houses](docs/godot-hillside.md) stand in their place, 191 with the roof that the survey of 2023 saw, half of them within 0.54 m.

- **An inn with two wings became a staircase.** The tool measures a house in squares along its walls, and this one bends, so its second half came out as twenty boxes in steps, each with a roof of its own. The number for how far it was off looked good. The aerial photograph beside the points said it at once. Houses that bend are cut now, sixteen of them here.
- **Crowns passed for gables,** with eaves at the knee and no room for a window. A plan says now how steep a roof can be where this is.
- **Shops without windows:** a wall too short for a whole pattern of shop, shop and door stood blind. It takes as much of the pattern as fits.
- **What hung on the old houses:** bushes from their balconies stayed in the air, a fence stood before every shop, and two palms lost their crowns to a new roof. `godot/fronts.mjs` looks for all three.
- **One test counted shares:** 17 panes without a frame were few among 4,559 and are many among 727. They are the same 17.
- **Skipped:** signs, yards and car parks before the shops, light from their windows on the street, trees.

Astra reviewed both halves and held them: nine findings. The weightiest: a wing could take the name of another house and push it out, plants from terraces still hung in the air where no new house was near, and a palm lost its trunk and kept its crown. Looking for that one showed that the wide road had left crowns up to 5 m beside leaning trunks for a day. All are repaired, each with a test but for the documents. It looked at the repairs once more and let them pass with four small findings, which are repaired as well: plants over ground that lies below the road, an outline that was mended before anybody could refuse it, a round roof too steep, and two numbers.

**Verified:** the five test parts of the engine; the whole native suite of Malibu in four parts, with `hillside` new in it; the beach row comes out of the changed tools byte for byte as before; [pictures before and after, and what it costs](records/runs/engines/hillside/README.md). Played by nobody yet.

## Lucia to Plaskett, a road below a roof, and hills beyond the hills · 26 December 2026

Branch feat/lucia, the engine's half is feat/rock-shed, its #76. Five stretches at once, from Big Creek past Vicente Creek, Lucia, Paul's Slide, Rain Rocks, Limekiln, Kirk Creek and Pacific Valley to Plaskett: 23 km, seven bridges, a rock shed, 104 houses of which a laser saw 78, 232,000 trees. The road is 75 km long now, in fifteen stretches. [Where the place stands](places/bixby/STATE.md).

- **The rock shed at Rain Rocks** (2014) and **Pitkins Curve Bridge** (2013) beside it: roof, end walls, line, height and parapets are off two laser surveys to about 0.1 m, length, breadth and spans are their builder's. The stones of the end walls are laid one by one, in the kinds and shares that photographs show. The tool makes any such gallery out of its measures.
- **Two landslides.** Highway 1 was built anew at Paul's Slide in 2023 and 2024, and every survey is older: on the old hill the road climbed 35 m in 100. Its line is the map's, its height the old road's beside it, and the hill is cut away above. Regent's Slide is open again and has the ground from before it.
- **The world had an edge.** The sheet of far hills around Bixby Creek ends 24 km from there. South of McWay Falls, on stretches that were out already, there was nothing behind the near slopes. It showed when the road crossed a line right at a corner, and one looked through the mountain at the sea. Two more sheets, and the tools plan the next by themselves.
- **Ground beside bends:** in six stretches, four of them out already, the fine ground ended 32 to 96 m from the road on the outer side of a bend. The data was there and nobody drew it.
- **Highway 1 ended for cars at Prewitt Creek,** a centimetre before its bridge, since the map has two points in one place there.
- **Skipped:** lamps in the shed, Caltrans' works at both slides, Limekiln's kilns and falls, and people and parked cars, which take marks on a photograph.

Astra reviewed the engine's half twice and held it both times: thirteen findings, then six, most of them in the first repairs. The weightiest: hills that were on their way came although somebody had turned back, the cure for doubled points broke the junction when the second point was the shared one, and widening a stretch stopped roads that come back along themselves. The second time: rounding decided whether the edge of a new bed was road or slope, a ban on turning went with the point it named, and the girder at Pitkins Curve was drawn past its own deepest place, so that its columns ended below it. All are repaired, each with a test that the old code fails. The repairs of the second review had no third look.

**Verified** on Atum World da9b3ff: the engine's five test parts and its CI; 128 files of older bridges, the streets of all stretches and Malibu's houses come out byte for byte as before; 60 views are real pictures and none of the 45 older ones has moved; all ten checks of play, six of them drives over a line far from the start; the ruler over all fifteen stretches, at most 13% over eight metres; along every line the swell is the same from both sides. All packs are in the owner's Drive folder and match the list. Played by nobody yet; frame rates were not measured.

## Big Creek, and a bridge from its engineer's own drawing · 26 December 2026

Branch feat/big-creek, the engine's half is feat/arches-in-a-row, its #73. The tenth stretch goes from Dolan Creek past the reserve at Big Creek: 5.0 km, Big Creek Bridge of 1938, 11 houses of which a laser saw 8, 61,494 trees. [Where the place stands](places/bixby/STATE.md).

- **The bridge** has two whole arches between two halves that end in the air. A laser from an aeroplane sees its deck, its piers and the backs of its ribs, and nothing below. Its engineer, H. E. Kuphal, published the drawing in May 1939. Laid over the survey, the two differ by 0.3 m at most, and the ribs fit within 0.08 m.
- **Highway 1 had a gap of 178 m there:** a track to the beach runs below the bridge, and the tool left the bridge out for it. The ruler that goes down the whole road after each build said so at once. A drive or a track gives way to a road now, as a path did since Esalen.
- **Trees grew on bare rock,** on all ten stretches: the sheet of how high plants stand cuts off the tips of crags and counts them as wood. The surface out of the same laser tells the two apart. The first rule for it was made at Big Creek and would have taken 360,000 points out of the first three stretches, where the survey is an older one that runs metres too low. The count alone gave it away. It is 38,000 on all ten now, and the light station stands on a bare rock.
- **Tracks shone like wet red brick.** Poly Haven publishes the packed picture of that scan with no roughness in it. The tool that fetches scans looks for that now. And the scan is of a red road, where the aerial photographs have pale dust: 32,000 points along the tracks, much the same on every stretch. `places/bixby/sources/tracks.py` measures it.
- **Three pieces of the bridge over the Little Sur River** had not been made again when the road there was. They are now.
- **Skipped:** the track goes on to the beach below the bridge. A stretch has one ground there, and not two on top of one another.

Astra reviewed the engine's half twice and held it both times: eight findings, then five. The weightiest: a tree on a steep slope passed for rock, one-way drives were left leading to where a way was cut, and streets on which no car may leave counted as ways out. All are repaired, each with a test. The repairs of the second review, and the roughness of the scan, had no third look.

**Verified** on Atum World 4bda8bc: the engine's five test parts and its CI; Malibu's houses built by it come out byte for byte as before, and so do the 15 older bridges here; 45 views are real pictures, and of the 41 older ones five have moved: the light station and McWay Falls without the trees on their rocks, and three by a bush or two; the play tests, the long drives in four parts now since one came near its limit; the ruler over all ten stretches, 54 km of lanes, at most 13.4% over 8 m; along all nine lines the swell is the same from both sides.

## Esalen, and a swell that turns towards the shore · 25 December 2026

Branch feat/esalen, the engine's half is feat/swell-bends, its #71, and fix/bridges-to-the-bank, its #72. The ninth stretch goes from McWay past Esalen to Dolan Creek: 4.7 km, bridges over Hot Springs Creek (1963), Lime Creek (1975) and Dolan Creek (1961), 47 houses of which a laser saw 35, 41,213 trees. [Where the place stands](places/bixby/STATE.md).

- **The surf stood across the coast in stripes.** From the road one did not see it, from above Esalen at once. The swell was a plane wave. It is reckoned over the surveyed sea bed now, for the whole road as one sea, and it turns towards the shore, closes up and goes round rocks. Its way, height and length are chosen.
- **Three bridges had stood on dams,** since the map forgot their `layer`: Anderson Canyon, the Big Sur River and Dolan Creek. The first two had been so since they were built. Both stretches were built again.
- **The first cure made a hole.** A path runs below the bridge over the Big Sur River, and the tool left out the bridge for it: 114 m of Highway 1 were gone. It showed when all bridges without the tag were listed once more, before anything was shipped. A path gives way to a road now.
- **The highway dived 2 to 5 m at the end of five bridges,** three of them on stretches that were out already: Buck Creek, Torre Canyon, Pfeiffer Canyon, Anderson Canyon, Hot Springs Creek. The map ends them over the slope below the bank. The test of the new line said that McWay and Esalen gave Buck Creek Bridge heights 0.9 m apart, and looking for why showed it. They go from bank to bank now, both maps agree to a centimetre, and the bridge is 80 m long, as the inventory has it, not 69.
- **And that cure had cut the highway in two** wherever a drive joins it. Everything looked right, but the car that drives itself stopped at the line. Both are found by a ruler now, `tools/streets/profile.py`, that goes down the whole road after each build: 49 km of lanes on nine stretches, nothing missing, at most 13.4% over 8 m, and lanes from line to line both ways.
- **Six houses** were drawn beside their roofs and moved by up to 4 m, as the laser has them.
- **Skipped:** Esalen's baths, pool, garden and lawns. The ground there is the photograph.

Astra reviewed the engine's half twice and held it both times. The weightiest: each stretch had its own waves, and the first repair, handing them on from one to the next, only moved the jumps to where the test did not look. All stretches are solved together now, and a test compares three pieces with one whole. One thing is left and named in the engine's changelog: at 45 degrees the swell comes in through another side of the map. The repairs of the second review had no third one.

**Verified** on Atum World ba8f28e: the engine's five test parts and its CI twice; Malibu's houses built by it come out byte for byte as before; 41 views are real pictures, and of the 38 older ones 23 have not moved, nine show nothing new but the surf, one the falls, and five the bridges and what stands beside them (one of those cameras was lifted with its road); the seven tests of play; the ruler over all nine stretches; along all eight lines the swell is the same from both sides. The engine's second half came up after the batch's two reviews and had none by another model family.

## McWay, and water that falls · 25 December 2026

Branch feat/mcway, the engine's half is feat/waterfall, its #70. The eighth stretch goes from below Partington Ridge past McWay Falls almost to Esalen: 5.2 km, three bridges (Anderson Canyon 1961, Burns Creek 1999, Buck Creek 1965), 25 houses of which a laser saw 12, 66,708 trees. [Where the place stands](places/bixby/STATE.md).

- **The fall is measured, not drawn by hand.** A survey of 2016 has 20 laser points to the square metre there: the edge, the foot and 24 m between them. Its breadth was read off a photograph with that height as the ruler. The water takes the time that gravity gives it, and its flow, which nobody gauges, is chosen so that it is as dense as on the photograph.
- **Its sound** is one CC0 recording of another fall. How loud follows from the power of the water and two published measurements. An edge in the way hides it, so one hears it on the beach and not on the road.
- **Looking at it from three steps away** showed bushes in the water, the needles of the wood above on the sand, and rings of foam that climbed the rock. The first two are rules in the engine now, for every place with a fall or a beach.
- **A test found what the picture did not:** on an invented cliff the water landed a metre and a half beside the foot that the survey had. It leaves its edge now as fast as takes it there.
- **Skipped:** the tunnel below the road to the look-out, spray, a wet wall, the terrace of the house that is gone.

Astra reviewed the engine's half twice and held it both times: fourteen findings, then ten in the repairs. The weightiest: faster water does not always land farther, since a ledge can catch it; water that never landed was put on the ground anyway; a stretch that was hidden could still be heard. All are repaired, each with a test, and named in the engine's changelog. McWay was rebuilt with the repaired tool: 24.5 m in 2.2 s.

**Verified** on Atum World b9953f4: the engine's five test parts and its CI; Malibu's houses built by it come out byte for byte as before; 38 views are real pictures and the 34 older ones have not moved; the three tests of play. Three of the seven runs and the first two sets of pictures ran out of time while other projects had the Mac at a load of 25 to 60. All passed afterwards. The new pin also brings the engine's breaking cars and walls (#66, #67, #69), which this place does not use yet: the same run takes 58 processor seconds with them and 66 without.

## Partington, and what the map had said all along · 25 December 2026

Branch feat/partington in both repositories (the engine's half is feat/plants-on-slopes, its #68). The seventh stretch goes from the gallery south of Deetjen's below Partington Ridge almost to McWay Falls: 6.2 km, Torre Canyon Bridge of 1955, 45 houses, 65,345 trees. [Where the place stands](places/bixby/STATE.md).

The tools built it in eight minutes. Driving through it and looking at each group of houses showed five faults, and four of them were on the older stretches as well:

- **Bushes on steep banks stood out like shelves,** since each was upright and pressed flat. They lie along the ground now, their stems upright.
- **Some hung over the white line.** A bush is broader than the cell it stands in. Beside a road it is now as low as keeps it out.
- **The first house beside the road was a heap of grey blocks.** The map draws it as three circles: a gallery in three redwood tanks. Circles are now found in any outline, and eight houses and tanks on these stretches are round.
- **Four bridges, Bixby's among them, were paved with asphalt,** though the map says concrete. They have their decks now. The aerial photographs show the same, too bright to measure the tone by, so that is chosen.
- **A road through the middle of a house** on Partington Ridge comes from a census file that nobody checked. The photograph shows no trace of it, so it is left out.

- **Looked at and left:** the viaduct at Sycamore Draw, the first 15 m of Torre Canyon Bridge, the tunnel to Partington Cove. STATE.md has them under what is wrong or missing.

Astra reviewed the engine's half twice. The first look found twelve faults and the second seven more: walls missing where a tank meets a house, a bush on the line between two stretches that lay flat, a tank as low as its ground because no laser saw its roof, a road too narrow to keep bushes off. All are repaired, each with a test. Two more houses count as measured since: 299 of 401 by laser, two by hand, 100 guessed.

Verified: all five parts of the engine's tests here and its check on GitHub at the pinned commit, and Malibu's 120 houses the same to the byte. In the place: import, 34 views from the real renderer, and six play checks (start, crossing, onward, both halves of the far road, saved games). The whole road is driven by a script; nobody has judged Partington by hand yet.

## Real houses along Big Sur · 25 December 2026

Branch feat/big-sur-houses, the engine's half is its #65. The lodges, shops and cabins beside the 32 km of Highway 1 had been plain boxes of old planks.

- **Measured:** the outlines of the map and the laser points of the USGS (2018, and 2016 where that saw nothing) give each house its roof and height on its own slope. 269 of 358 are measured, off by 0.2 to 0.6 m in the middle. 87 lie under trees and get a stock house. The lighthouse and the keepers' house of Point Sur were measured by hand in the same points.
- **Invented:** walls, windows, doors and paint. They follow the manner of the lodges and of the light station as photographs show them, by rules in `places/bixby/sources/houses.json`. None of those pictures is in the game or in Git.
- **The map was wrong on the rock:** eight houses of Point Sur stood 5 to 7 m beside themselves and four at Bixby Creek as well. Corrections lie in the plans now, `sources/road/onward.json` and `sources/stretches/bixby/roads.json`. At first they were only in `map/changes.json`, which the step `roads` writes anew, so the next rebuild would have lost them.
- **An independent review** of the engine's half found ten faults, all real. The gravest: a bare slope passed for a roof. Five houses here had got theirs from soil and boughs. All ten are mended with a test each.
- **Skipped:** porches, stairs, chimneys and signs. What one bumps into is still the outline of the map.

- **The second look** found six cases more, two of them grave, all mended. Looking at the inn itself showed one that nobody had named: a low shed at the back pulled its floor half a metre into the ground, and 47 other houses had the same.

Checked with the engine at its merge: all five parts of its tests, those for houses and roads again after the last commit; six play checks here; thirty views, of which one of the 25 old ones changed, Castro Canyon Bridge with houses behind it. Malibu's 120 houses come out the same to the byte. Speed over a line: 23.3 and 18.6 ms a frame with the houses, 20.2 without, so their cost is below what this Mac can tell apart.

## Nepenthe, and a road read out of two summers · 25 December 2026

Branch feat/nepenthe in both repositories. The sixth stretch goes from Pfeiffer Canyon past Nepenthe and Deetjen's out onto the high coast: 6.8 km, Castro Canyon Bridge of 1937, 51,483 trees. [Where the place stands](places/bixby/STATE.md).

The tools built it in ten minutes, and driving through it showed five faults, all in the tools. Castro Canyon Bridge was missing, because a drive that joins the road 0.3 m from its end counted as a street below it. The road lay up to 4.8 m off where trees hide its yellow line in the photographs of 2024: those of 2022 show it there. Four houses stood in the road, as the map draws houses under trees by guess. A corner of the ground lay in the asphalt where the bridge begins. And banks that lie in deep shadow on the photograph were black at noon. For that last one the first remedy asked the infrared what is bare ground, and caught a twentieth of it: in shadow bare rock is as green to the infrared as a wood. The laser survey knows better.

The check that drives over every line then failed: Nepenthe met Big Sur with a kink of 1.8 m, since one was traced on two summers and one on one. Big Sur was built again, and then the next line had 2.2 m, so Molera was too. That was worth it for another reason. The photograph of 2022 shows the yellow line on the bridge over the Big Sur River, and the bridge had stood up to 7 m beside it. All lines but the first now meet within 0.3 m.

`tests/onward.gd -- far` grows with the road and came near its limit, so it can be shared: `far 0/2` and `far 1/2`.

The check of saved games ran out of time in Nepenthe, and not for want of a faster computer. Whoever gets out of a car is set down where one can walk to a road, and between these cliffs the search paced off square kilometres. In the game that would have been a frozen picture of minutes. It takes a tenth of a second now.

Astra's review held it back with ten findings, all right. The remedy for the hillsides had opened a trap in towns: a closed yard of a hectare counted as a way out. The one for the asphalt at a bridge had left a slit beside it. Houses could have moved into a drive, a short bridge would have lost the street below it, and a fresh copy of this repository would have ended at Big Sur without a word: the far checks now say so if part of the road is not there.

The second look, the last one a batch gets, found five things more: what one drive gained made up for what a house took of another; roads that no picture corrects had been kept clear at less than the width they are drawn; a short underpass off the middle of its bridge was not seen; a summer counted as whole by the boxes round its pictures and not by their outlines; and the packs of the game data were not there yet. All are mended, the first four each with a test in the engine. The three stretches read again with it have the same lines, heights and houses as before.

## A quicker start, and a floor for the redwoods · 25 December 2026

Branch feat/quick-start in both repositories. The game read a saved game only after it had built the bridge, and then built the place where one had stopped. It now reads first: 21 s in Big Sur in place of 30.

The ground below the redwoods was the bare grey of the open ground beside it, the poorest sight on the best stretch. Neither laser nor photograph sees through a wood. So it leans on what people have recorded there (iNaturalist) and on two photographs from the park: ferns in drifts out of a scanned model, and litter that is red below redwoods and grey below alders. The first try had one colour for all, and the river bank turned orange. The comparison of pictures showed it.

One check failed at its very end by chance: Godot's stand-in for a renderer loses count of meshes when two threads make them. The engine had a remedy that the road did not use.

Astra's review held it back with nine findings, all right and all mended. Two would have met whoever plays: a saved game still waited for the stretch beside its own, and who had saved on foot far from every road came back without a car, because the game looked for a lane near the walker. My test had asked only that the bridge was not built. `tests/onward.gd -- saved` now asks what is built before the first picture and stops far out in the hills, and it fails with the game as it was. Ferns had grown in the lanes on three stretches, 308 of the places looked at, and below trees that were left out for the road. On all five the nearest now stands 1.3 m beside a lane.

## Highway 1 into the redwoods of Big Sur · 25 December 2026

Branch feat/molera, the engine's half is feat/woods. Two more stretches, Molera and Big Sur, and the first redwoods. [Where the place stands](places/bixby/STATE.md).

The first pictures were poor: thin saplings where groves of 50 m stand, blocks of flats beside the lodges, trees like candles. All three came from guesses where a survey was at hand. The tall redwoods are now built to 128 of their kind that the laser saw standing free, and houses have the height that it saw, not the two to four storeys of a random number.

The car then lost its way at Fernwood. A house stood in the lane, because the road lay 4 m beside the real one: under trees the search for asphalt had taken a car park and a side road for it. The yellow line on the photograph now leads. A second fault hid behind it: the tool that lays out the streets thins bends by up to 0.5 m, so two stretches with different neighbours met with a step of a metre. Both are mended in the engine, for every road.

Between the redwoods a frame took 38 ms, half of it for shade. It takes 15.6 with a shadow map of 2048 and trees whole up to 24 m. A trial with pictures that throw the shade of far trees saved 0.3 ms and spoilt the light under the trees, so it is gone.

The game data of these two do not lie in Git but in the owner's Google Drive, as they decided, packed and checked by Atum World's `store.py`.

Astra's review held it back with nine findings, all right and all mended. The bad one: where two roads run side by side and only one has a yellow line, the engine drew both onto it. This coast has no such place yet, the road to Malibu has. Beside it, crowns that had been cut back from the lanes were made broader again when they were drawn, a picture of a stretch that is not here showed another one under its name, the count of measured houses was too high (237 of 300 it is), and nobody else could have fetched the bark and the leaves or measured the redwoods again. `sh sources/rebuild.sh shared leaves crowns` does now.

A second look showed that the first repair was half of one: beside a road that is told to stay, or on patchy asphalt, the roads still fell together. Now no road goes further than halfway to the one beside it, in five more cases that the repair before failed. The road here comes out the same to the byte.

At 07:00 this work brought the computer down: three stretches built at once filled its 8 GB, and both games that can be played in a browser went with it. They were back 25 minutes later. The step that needed most takes 1.6 GB now, and stretches are built one after another.

## The real houses along Malibu's beach · 25 December 2026

Branch feat/beach-fronts, the engine's half is its #54. The sea side of the highway had a few slabs of the browser game, all alike, with sand between them. [Now 120 houses stand there](docs/godot-beach-houses.md), each where the county's map has it, as high and under the roof that a laser survey saw, with garages at the pavement, walls, hedges and slits of sea between them. Windows, doors and finishes are invented. [Evidence](records/runs/engines/beach-houses/README.md).

Reused: the fronts that the session for Hanoi has built into Atum World, its lamps over doors, its reader of laser surveys and its ruler along a road. New there: `tools/houses`, from outlines and points to dressed houses, eight scanned walls and roofs, and a chapter in the playbook. Left here: outlines, rules and style of this row, and `godot/fronts.mjs`, which takes the old houses out of the browser game's bake.

What tests did not see and pictures did: ten "new houses" were trees and four roofs began below the ground. What pictures did not see and a test did: doors 75 cm high, and narrow houses without a door because it was counted twice.

Astra's review held it back with ten findings, all right and all mended. Sky showed between a wall and the sloping roof before it, walls ended above sand one can walk on, doors opened into hedges, a hedge crossed the pier's car park, and records for a street with houses on both sides came out wrong. My notes also said that only outlines had been asked of the county, when the first download had held addresses as well. That file is deleted, nothing of it was ever in Git, and the tool now asks for the outlines alone. The tests claimed more than they looked at, and look at it now.

Looking again at the repaired pictures showed two more: half a palm stood on a roof as a tower, and dark streaks at the feet of walls came from the pattern in which the shade of the surroundings is sampled. Both are mended in the engine.

Astra's second look found that the first repair had left seams of 5 cm and had made 198 pairs of wall twice in one plane, and that two others were not finished: a house in a corner of two streets, and a cut file of shadows. The engine's test now asks of every wall that it is made once, from its lowest to its highest place, for both invented settings. Malibu's 120 houses pass the same question.

## Malibu's highway at its true width · 25 December 2026

Branch feat/true-width, the engine's half landed as its #53. The road through Malibu had been half as wide as it is, 12.6 m and not 25, since the browser game drew it so and nobody had laid a photograph over it. [Now it is measured](docs/godot-highway.md): two lanes each way, one between them to turn from, 341 parked cars where a photograph of 2010 shows them, and the lines, arrows and crossings of the real road. The guard rail along the sea, which is not there in reality, is gone. [Evidence](records/runs/engines/highway/README.md).

Reused: Atum World's ruler along a road, its parked cars and light copies. New there: a finder of cars parked along a kerb, and hundreds of them at the cost of the near ones. Left here: `godot/highway.mjs`, which widens a road that the browser game had baked, since no other game has one.

A dozen tests failed on old coordinates, and between them they told of three real faults, all mended: the charger did not know the car beside it, a car driving by itself thought it was stuck while its driver got in, and at Surfrider Beach it tried to come to its stop again for ever. The tests are now written in terms of the road's own lanes and kerb.

The first measurement had the parked cars at 2 to 6 ms a frame with waits of up to 34 ms. It is 1.5 to 3.5 ms now, and the longest wait is 3 ms.

Astra's review held it back with nine findings, all right and all mended. Two were bad: trips saved on the narrow road went on with the player inside a fuel pump, or with a car nobody could get into any more. My test had saved its older trips with the new game. Now fifteen real ones, saved with the game of 24 December, are kept in `godot/fixtures/older_trips`, and `older.gd` moves such a trip over to the wide road. The others: a car that waited for a walker vanished after 25 seconds, the pier's old crossing lay in pieces beside the new one, one could walk into some cars near the car park, the outer lane sounded of sand, and four things in the engine's finder and its parked cars. Each has a test that fails without its repair.

A second look at the repairs found that the first of them was not good enough: R could put the player into a corner from which nobody gets to the door, a walker could come back inside a parked car, and one beside the pier's mast was sent 2 km to the café. Two smaller ones went with them. Its saves are among the fifteen. R now tries each place with the very plan that F uses.

## A summer's day on Malibu's beach · 24 December 2026

Branch feat/beach-day, the engine's half landed as its #52. [What was done, what is chosen and what is still wrong](docs/godot-beach-day.md). [Evidence](records/runs/engines/beach-day/README.md).

A photograph for NOAA, 0.3 m a pixel, shows every parasol of one day in 2010. A new tool finds what lies and stands there, and another makes a day of it. NOAA's sharper set named 2024 shows this beach after the fires of January 2025, so it was put aside.

Reused: Atum World's visitors, its shapes and cloth, its ruler along a road and its reader of aerial photographs. New there: the finder, the day, people who come and go unseen, five things for a beach, six people who sit and two who stand. Left here: the outlines, the shares, who is on the pier, and an adapter that knows this game's sand, houses and stones.

Astra's review held it back with eleven findings, all right and all mended. Three a player would have met: a trip saved on the beach at night went on at noon in the middle of somebody's chairs with no way out, whoever had the player's bench stayed on their lap after a reload nearby,
and one could not get up beside a neighbour. The test had asked with a walker of 0.25 m and the game with one of 0.63. It now goes through real saved trips on every place where somebody sits that one can walk to, 90 of them, and on every taken bench.
In the engine the poles were lit from inside out, a party could come in two halves, and somebody freed left a block of air. The document claimed more than was measured in five places.
A second look at the repairs found one more, in the tool, and nothing in the game. All native checks pass on the repaired build. Of the 15 fixed views ten show no difference, and the others moved by at most 0.18 of 255 steps, at the pier.

## Shade one can see into, and a quicker Point Sur · 24 December 2026

Branch feat/road-store. Under the trees at the Little Sur River the ground was black in the afternoon. The aerial photograph has the crowns and their shadows on it, the game drew both again, and the shader took crowns for scrub besides. Each stretch now has a small picture of what the ground is like there, out of the open ground beside it.

Point Sur drew slower than Bixby Creek though it draws less. Switching parts off one by one led to a single line in the shader of leaves, which sent them all to the pass for transparent things. Without it a frame there takes 13.7 ms from inside the car, not 16.9, and 13.2 at Bixby Creek, not 14.6. While driving into Point Sur it is 15.1 on the mean, not 16.8.

The photographs of the ground are packed for the graphics card and have smaller copies now: 970 MB of pictures, not 1,113.

Reused: everything, and all of it went to Atum World: `planting`, `landscape`, `onward`, `tools/landscape/growth.py`, and `tools/play/store.py`, which keeps large data outside Git. Left here: the three small pictures, and a measurement that can start at any line.

Checked: eighteen views before and after each step, in which only the ground under trees changed, and flicker between frames that move by 3 cm, which did not grow. A test then crashed once and never again. The crash report led to a fault of Godot 4.7.2: a line whose types it does not know may crash when several threads run it for the first time. What threads run in the engine has types now.

An independent review found eleven faults, all mended: five in the store before it held anything, a photograph read one metre beside the survey, ground without trees that counted as hidden, and a measurement here that could succeed without crossing the line. The trees were found again with that metre put right. There are 47,169 on the three stretches' own ground. The 54,457 given before could not be reckoned again.

A second look at the repairs found seven narrower gaps, nearly all in the store, such as a folder that becomes a link while a pack is laid out. They are mended in Atum World's #47, which is merged and pinned here. Its five parts of tests and the three checks of this place pass on that commit.

Not used yet: the store. Where the data go is still the owner's to decide.

## Point Sur, the third stretch of the road · 24 December 2026

Branch feat/road-point-sur. Highway 1 goes on past Point Sur to Andrew Molera State Park, 12 km from the start. The tools made it alone from the road's line. Looking at the pictures then showed what they got wrong, and nearly all of it was wrong for any place like it, so it was mended in Atum World's #45.

Reused: everything. New there: ground of its own for a landmark off the road, a sea that goes on past the edge of its survey, pavements that no longer lift the country beside them, streets built in 84 seconds instead of more than five minutes, and a car left two stretches back that keeps its height. Left here: one line that gives Point Sur its rock, four views and three places where the car stops by itself. Left alone: the light station's own shape, which a photograph and its plans could give.

Faults found on the way: the sea was missing in two wedges 5 km long, a kerb ran along miles of open coast because of two short footways, and a walker stood on ground that was gone after a jump to another stretch. A test had set two heights equal before it compared them, and so hid that a parked car sank by 49 m.

An independent review found six more faults, all mended: walls missing round pavements where a town ends, stretches that could draw one ground twice, a slip in a name that went unnoticed, a car of an older saved game under its street, an interface of the engine that asked for more than it said, and trees counted twice where stretches overlap.

Checked: `tests/onward.gd` now drives over every line there is, so each new stretch is checked by itself. Start, crossing, eighteen views, the fourteen old ones unchanged.

## The road from Bixby Creek to Malibu, the first piece · 24 December 2026

Branch feat/road-south. The owner asked for the road between the two places. It is 476 km of Highway 1 and 101. The way there was to have it made by tools: they cut it into stretches of about 4 km and make each out of public maps, laser surveys, photographs and the national inventory of bridges. The game reads the next one while somebody drives and lets the last one go. Two are there, from Rocky Creek over Bixby Creek to the Little Sur River.

Reused: everything a place had already, namely ground, streets, bridges, sea, plants, traffic, sound. New in Atum World: `onward`, the cutter, the finder of a road, plain bridges out of the inventory, and data packed to a third or less. Left here: the list of stretches, what grows where, the lookouts with cars and visitors, and the views.

Faults found on the way: other cars drove at 9 km/h because of a turn 1.2 km ahead, a bird had become a redwood, and Godot stood still for ever when a mesh was read back while a thread worked. Jumping to a far stretch left the car in a town that was gone, which the third stretch showed.

An independent review found fifteen faults, all mended. The ones that mattered here: a stretch that cannot be read left a road into nothing, a saved game could be overwritten when its stretch was missing, cars in the middle of a turn were lost at the line, and at the end of the road the car did not turn back.

Checked: the engine's tests with two invented roads, start, crossing and the line both ways here, fourteen views, and the pace over the line. The whole way to Malibu Pier cuts into 101 stretches without an error, but only two are in this change. A third, Point Sur, is made and comes next. At 12 ms a frame it is as quick as before. Single stops of up to half a second came at another place in each of four measurements while other programs had filled the memory. That this is the cause is likely, not proven. Not checked: other computers than the M2 with 8 GB.

Open: one stretch is some 32 MB, all are 3 GB. Where they live is the owner's to decide.

## Bixby Creek, what one hears · 24 December 2026

Branch feat/bixby-sound. The sea there was silent. Now it is heard along 15 km of real shore, as loud as waves of 1.6 m are, by a line of ours through published spectra: some 56 dB(A) on the bridge, 51 at the lookout and next to nothing behind the hills. A cliff's edge muffles it, single breakers stand out, wind goes through the plants that are drawn, and nine kinds of birds sing from real recordings of the region.

Reused: the engine's sound banks, its land, its plants as perches. New there, in its #43: the coast's sound, the tool that finds the shore, birds that live somewhere, a bank of nine, and another wind for all. Left here: one plan and one line. Malibu got the new wind. Left alone there: its own surf, which keeps time with its drawn waves. The birds could go there next.

Faults found on the way: the shared wind had been recorded at a living room's window. A spectrogram of twenty seconds at Bixby showed its whistle, and a chirp every five seconds. Nobody has listened to the mix yet. How loud and how often birds sing is chosen.

An independent review found eight faults, all mended. The two that mattered here: a hill 14 m high was missed between two looks at the ground, so that the sea was 6 dB too loud behind it, and a third of the breakers came out too quiet, some by 17 dB. Now the quick way is within 0.4 dB of one that looks at every metre, for 0.2 ms a frame.

The engine's build stood still once more while Godot was quitting. The cause is in Godot 4.7.2: it never ends if work of low priority still waits at that moment. The engine now sees to it that none does, which a player could have met too.

Checked: the engine's tests, the start and the crossing here, 20 seconds of the mix as a spectrogram. The sounds cost nothing one could measure in a frame.

Malibu had the same wind from the same window. It takes the canyon's now, with the same recipe; its other 39 sounds are the same bytes. Its sound test passes on the played build with the new pack.

## Bixby Creek, visitors at the lookout · 24 December 2026

Branch feat/bixby-people. Six people stand in the big turn-out, where the photograph of 4 June 2024 has small dark figures: one alone, two who talk, three together. They look round, talk and take pictures of the bridge with motions recorded from real people. One cannot walk through them.

Reused: the engine's tool that reads places off a photograph, and Microsoft Rocketbox, which already drives the traffic. New there, in its #42: people who stand about, bent on the graphics card in one draw each, eight of them ready, and the tool that makes more. Left here: six marks and what each likes to do. Left alone: Malibu, whose beach and pier could take them next.

Faults found on the way: a recorded motion that began with the hand 79 degrees off, and black spots in the hair of all drivers seen from behind. Chosen, not measured: who they are, their gaze and what they do.

An independent review found six faults, all mended in the engine and here: hands left their way by up to 22 cm between two frames of a motion, a visitor whose file is missing went unnoticed, and one taken away left something unseen to bump into. The tests now ask for all six. The photograph proves that something stood there, not who.

Checked: the engine's tests and a picture test on the graphics card that the old way of drawing fails, the start and the crossing here, and nine views drawn again. No measurable cost for a frame.

## Bixby Creek, the cars in the turn-outs · 24 December 2026

Branch feat/bixby-turnouts. Fifteen parked cars stand where an aerial photograph of 4 June 2024 shows them, within half a metre. The highway lies under its real yellow line, which the map had some 2 m aside, and its paint goes on past the turn-outs. Five more makes drive, 26 cars in all. A ninth fixed view shows the turn-out.

Reused: the engine's cars, parked-car drawing and streets. New there, in its #40: a tool that lays a road out straight with a ruler to read cars off a photograph, roads that follow their paint, paint past a lane, parked cars beside a road, traffic that slows only at real bends, and spots kept bare of plants. Left here: the fifteen marks. Left alone: Malibu, which would get the traffic's new pace with its next pin.

Faults found on the way: a parking aisle in the map does not exist, so it is taken out in our own corrections. A pole beside the road had been drawn as a tree. Traffic crawled at 25 km/h where the line has points a few centimetres apart.

An independent review found twelve faults, two of them here: a rebuild went on after a failed download, and the road north of Rocky Creek followed a line that nobody had seen there. The others were the engine's, such as traffic that took a corner near the end of a lane at full speed. All are mended, with a test each in the engine. A second look found that traffic waiting behind a car parked in its lane could shut a junction, so such a car now narrows the lane, and who does not fit takes another way.

Checked: the engine's tests, the start and the crossing here (33 s, no wheel more than 0.02 m off the road), nine views, and a frame's time of 12 to 14 ms on the Mac mini. Chosen, not measured: the makes, and which end of a car is the nose. Not done: people.

## Bixby Creek, the second stretch · in progress since 24 December 2026

Branch feat/bixby. The owner chose the coast at Bixby Creek Bridge as the next stretch of the road trip. [places/bixby](places/bixby/README.md) is a place on Atum World made from its starter: surveyed ground and sea bed, the roads laid on an aerial photograph, the bridge from laser points. The tools for it are in the engine since its #39.

Now 22,336 trees and the scrub stand where a laser saw them, hills go on for 24 km with the air before them, and one begins at the car's door. It plays at some 60 frames a second on the Mac mini and [in a browser on the tailnet](places/bixby/STATE.md). [Eight views](places/bixby/docs/views.webp).

Reused: the engine's streets, car, sounds, light, starter and stream, and the planting code of its draft #26. New there: the ground, sea, bridge, colour, growth, thicket, distance and air, with a guide in ten steps and tests on two invented coasts. Left here: addresses of the surveys, measures of the bridge, which plants grow. Left alone: Malibu, native and browser.

Faults found on the way: Godot reads a uniform in place of a local name, so sea and far trees drew white, and six older shaders had the same trap. The bridge's deck counted as a row of trees. The map names everybody who drew it, so those names were taken out of the file and are no longer asked for. Godot without a screen loses count of meshes that several threads make, which failed a test once in ten runs.

Rocky Creek Bridge, 850 m north, was a road over nothing. The engine's bridge builder made its arch, columns and towers from laser points with a new plan alone, no new code. Both bridges now wear a scan of plain poured concrete: the first one read as brickwork.

An independent review of the engine's half found 15 faults, all real: getting out of the car on the bridge dropped one into the creek, builds removed files that were not theirs, land freed while plants grew stopped with an error. All are fixed there with a test each, and the data here is built anew. A second look at those repairs found nine more, among them a car door beside the railing that opened onto the drop, mended as well.

The ground has a height every 2 m instead of 4: cliffs and road cuts are crisper, for one to three milliseconds a frame and 25 MB more in Git.

The browser game's tests failed with the place beside it. Vite reads every page in the repository for its libraries, stumbled over the engine's stream page, and then reloaded the game in the middle of a test. It now leaves places and the native game out.

Not done: parked cars and people in the turn-outs. A plain question left open is which plants really stand where.

## Real sand and beach plants · 24 December 2026

Landed as #68. The dry sand looked drawn and the dunes had tufts of brown spikes. Now [footprints, ruts and ripples](docs/godot-sand.md) come from two scans, and beach bur and sea rocket from photographs stand where the spikes were. Nobody has ever reported a tall dune grass near here, so none was made. Towels are as thick as towels. [Evidence](records/runs/engines/sand/README.md).

Reused: the shore and plant code of Atum World, the damp sand scan the game already loads for single grains, and the places of the old tufts. New there: a tool that finds a scan's depth in metres, one that cuts leaves out of photographs, the packed sand and plants, plants that follow the ground, and sand that follows a shore. Left here: where it is trodden and where rippled, and which plant stands where. Left alone: the browser game's sand and tufts.

Faults found on the way: the first scan had the tracks of one tractor, which would have come back every few metres. Beach bur was white on one side and black on the other, because a mat was lit like a dome, and it floated over slopes. The old formula drew ruts on top of the scanned ones. A test found that the scan's ruts ran 29 degrees askew at both ends of the beach, since the coast bends and the sand had one direction. The engine lays it along the road's line now.

An independent review found that the plants did not stand where the browser game has its tufts, because the bake left out some of its random draws, and that ruts jumped by up to 45 cm from one stretch of sand to the next in a bend. They jump by 1.5 cm at most now, and a test walks the whole road to say so. Four smaller faults went with them.

A last look with the texts on found a dark line down the middle of the screen, in the 0.4.0 app as well: the credits, one letter wide, beside a key sheet that had never been opened. The engine's legend is hidden from the start now.

The owner asked for this build in a browser. It needs a real graphics card, so [it runs on the Mac mini and is played from a browser](docs/godot-stream.md) on the tailnet. The tool is Atum World's `tools/play/stream`.

## The car park beside the pier · 24 December 2026

Landed as #67. Where aerial photographs show 86 stalls the native game had sand behind a railing. Now [the car park](docs/godot-car-park.md) is there: ground, kerbs and paint from a laser survey and four years of photographs, 27 parked cars, four lamps, bins, a bench and the neighbour's wall. One can drive in at the pier and out at the other end, and walk everywhere. [Evidence](records/runs/engines/lot/README.md).

Reused: the engine's cars, bench, lamp glass, wet ground and solid shapes, light copies of cars from Atum World's draft #26, the laser reader, and the game's own scans of asphalt and concrete. New there: the tool that measures and cuts a car park, the script that draws it, the one that stands cars in it, and a street lamp. Left here: the plan, the colours, the bins, the wall, and the rules for what stops whom. Left alone: the browser game.

Faults found by looking and driving: scraps of the old kerb and heads of old lamps that hung in the air, grass through the tar, lamps without light, light copies of cars that look crumpled from 12 m, which is why up to ten are whole ones now, and a centimetre between road and apron over which the driver stumbled as they got out at the pier. Clearing the ground also turned a list of triangles into an indexed mesh, and the step that swaps the pier's lamps passed it by.

An old fault came up as well: the self-driving pulled out around a standing car, ended 50 cm beside its lane where 42 are allowed, and waited there. Its longest escape in the test is 36 s now. It was up to 60.

An independent review found that walkers could edge into parked cars, that they jumped at the beach edge, and that getting out at the pier failed in the tests' small world, which had the lowered sand without the car park on it. The road owns the car park's ground now, so whatever simulates has it. Nine smaller faults went with them.

Next here: sand ripples and dune grass that look too regular up close, the attendant's kiosk and the steps to the beach.

## Playing on a phone · 24 December 2026

Landed as #66. The owner asked to play on a phone and the game had no controls for one. `src/touch.js` puts a stick and four buttons on touch screens. They press the keys the game already listens to, so no part of it had to learn about fingers, apart from how far the wheel is turned, which follows the stick. Looking around follows one finger by its own distances, since phones do not report them. The map is tucked away, stories wait for a tap, and the speed and the next stop moved out from under the thumbs.

Checked by `npm run lab:phone` in an emulated phone held sideways and upright: drive, steer while looking, brake, get out, walk, get in, self-drive. Not tried on a real phone by us.

Local to the browser game: it is a page, and the native game has no phone build. A second game in a browser would be the reason to share it.

## The coast's real heights · 24 December 2026

Landed as #65. The coast's plan was surveyed and its heights were drawn: the road stood 2.3 m over the sea instead of 5.2 and the sand ran out to an invented bed. Now [the beach, the waterline and the seabed](docs/godot-coast-heights.md) come from a public model of land and sea. The pier has legs, the bank beside it is a bank, and 59 drowned boulders are back. [Evidence](records/runs/engines/heights/README.md).

Reused: the browser game's own code for sand and sea, fed with other heights on its way into the native bake, and the engine's boulders and shore, which followed by themselves. New in Atum World: `tools/measuring/ground.py`, which reads land and seabed out of a published model onto any place's grid. Left here: the grid, how the real heights fit a flat road, and one file with the sea's height, which three scripts used to hold each for itself. Left alone: the browser game's coast.

Faults found by looking: umbrellas hung in the air, because the browser game puts them down only when somebody comes near and nobody walks in a bake. They had hung there before, unnoticed. Wave troughs drawn for a steeper bed laid the real one bare.

Fault of my own: a test that still expected the old coast wrote out the difference of two large maps, took 11 GB four times over and restarted the Mac. Nothing was lost. Maps are compared without that now, and the local runner stops its tests when memory runs low.

An independent review held the engine half until the tool read a model's unit, scale and mask, and found six smaller things, among them wet sand that followed other waves than the water and a cache check that would have passed old heights for walkers. All fixed.

Next here: the parking lot behind the bank, then sand ripples and dune grass that look too regular up close.

## Boulders where they really lie · 24 December 2026

Branch feat/boulders. One stretched scan of a reef lay every sixty metres along the water. An aerial photograph showed clean sand there, and a bank of boulders beside the pier that the game did not have. Now [675 stones](docs/godot-boulders.md) lie in their real places, all but nine of them measured by a public laser survey. [Evidence](records/runs/engines/boulders/README.md).

Reused: Poly Haven's CC0 scans, the engine's thinning, and its field that shades the ground. New there: a reader for laser surveys, a tool that finds and measures single stones, one that packs scanned models, five boulders and `stones.gd` that lays them. Left here: the outlines, the measured rows, the tones, the sea's height. Gone here: the reefs in the bake, their material, its light, its tests and the script that upgraded an old cache.

Faults found by looking and by invented ground: stones measured a third too wide, a heap that came apart when that was fixed, one scan that was black in the sun because its shading picture belongs to another layout, and stones that stood on the ground where they could not be drawn out enough. The first version cost 5 ms while the renderer's own clock said nearly nothing.

An independent review found that 69 stones hung over the seabed, up to 1.1 m, since the game's sea surface had been given to them as ground. They stand on the bed now and 61 that the water covers are left out. The test looks at the whole lower side of every stone against the drawn ground. The bake stops at any reef, however it is written. In the engine: scans are chosen by the height they really take, two packs no longer run into each other, scans with their data laid out in other ways are read or refused, empty survey boxes say so, a store cannot send the reader out of https, and the READMEs promise only what was measured.

The follow-up found all of it fixed and three small things in tests and words, fixed too. The scripts that compare fixed views and run tests side by side lived on one Mac and are in Atum World's `tools/play` now.

Looked at before moving Malibu's boarding upstream, and stopped: Atum World's draft #24 already solves it in general.

Next here: the beach itself from the same survey. The game's bed drops off where the real sand lies at the waterline.

## Real pumps and charging posts · 24 December 2026

Branch feat/forecourt. The station's pumps and chargers were coloured boxes and the charging cable ran through the air. Now they are [built from measured photographs](docs/godot-forecourt.md), the cable hangs, lies and ends in the car's own port, and the canopy is lit at night. [Evidence](records/runs/engines/forecourt/README.md).

Reused: the finishes, thinning and shading that Atum World has for cars. New there: a tool that finds the cameras and the measures of a thing from a few photographs together, solids made from rules, two finished fixtures, `fixture.gd` that stands them anywhere with a place's own pictures, and `cable.gd`. Left here: what stands where, prices, names and colours, in one file. Left alone: the browser game, which keeps its boxes.

A free model of a pump served for reading depths, which photographs from the front do not hold. No downloaded mesh is in the game.

Faults found by looking: a guess held as a measure had bent two solved cameras, and the post's arch with them. Thinning gave up the narrow dark rows along gaps, which put streaks across white paint. The plug stood 10 cm off the car, because the port's place came from the browser's car. The engine's tests hold the first two, this game's `forecourt` test the rest. `npm test` had stopped at its second step since the road cars, because the importer's test knew one asset only. It now reads the importer's own list.

An independent review found eight things, all fixed. A nose-in car had the cable under it. A scenery cache from before would have put the boxes inside the new pumps without a word, so the build refuses one now. In the engine, fine steps could be stepped over, a finish of one triangle crashed the shading, photographs of another size came out wrong as drawings, and the READMEs promised more precision than the measures have. This game's test compared the plug with the same numbers that place it. It now looks at the body that is drawn, parks the car at ten places and angles, and stands a second station.

## People at the wheel · 24 December 2026

Branch feat/driver-fit. The real cars had dark glass and nobody in them. Now nine Rocketbox people drive them. [What changed](docs/godot-traffic.md#people-at-the-wheel--24-december-2026), [evidence](records/runs/engines/drivers/README.md).

Reused: Atum World's cars and traffic, the avatars this game's cast comes from, and the engine's tool that thins and shades meshes. New there: `tools/people/seat.py`, which puts a person of that skeleton at a wheel, at handlebars or on a chair from points in metres, ten finished drivers, and clear front glass per car. Left here: who drives which car.

Faults found on the way and fixed in the engine: two women came with corners without a direction, which broke the shading. Cut-away hair turned black when the picture was made smaller, which shows as dark edges from afar. Tail lamps glowed into the cabin. The engine's tests hold the first two, and that the lamps are told to stay dark inside. How that looks was judged by eye.

An independent review found more in the engine, fixed since with tests: a car sheet from before this day crashed instead of staying dark, a person whose limbs are quite straight at rest came out broken, and an app made with the engine's own tool had its credits only inside, where nobody can open them. It also found that the cost given here was not measured with all twelve drivers in view. It is now.

## Real cars on the road · 23 December 2026

Branch feat/road-cars. The traffic was one hand-made car in twelve colours. Now a Volvo S90, a 1975 Porsche 911 Turbo, a Defender 110, a Volkswagen bus and a Jeep Wrangler drive beside Model Ys, with their own wheels, springs, lamps and paint. [What changed here](docs/godot-traffic.md#the-cars--23-december-2026), [evidence](records/runs/engines/road-cars/README.md).

Reused: Atum World's car, lamps, glass and traffic drawing. New there: `tools/vehicles/adopt.py`, which turns an openly licensed model into a car folder from a recipe without code, and `fleet.show_rows` for games like this one that move cars by their own rules. Gone here: the traffic mesh, its lamp shader, its lamp test and the lamp timing in `main.gd`.

Looked at and left out: about fifteen other free car models. Some carried parts named after another car or a game, so it is not clear where they came from. Some were too rough.

Faults found by looking, each now fixed in the tool with a test: panels thinned until the paint showed dents, a stand-in cabin poking through the Jeep's doors, inside-out rims, and scraps of inner panels showing as black specks from afar. Windows of empty cars looked shattered, in the Model Y as well, because the far panes were drawn over the near ones.

An independent review found more, fixed since: a car took a loaded save for a drive at 2,216 m/s and lit its brake lamps, bodies stood up to 31 cm out of the middle of their room, and two cars could have shared a number in games that name their cars with words. Credits now give the address of the licence. A second look found that nobody could open the NOTICES.txt that the screen names, so the ZIP carries it beside the app, and that a save from a moment ago still jolted the cars. `road_cars` now opens the whole game, saves, drives on and reads the save.

## Malibu on the shared parts · 23 December 2026

Branch feat/shared-car. Atum World now has what a second place would otherwise write again, so this game dropped its own copies: mirrors, wipers, rain on the glass, lamps, photographs, the rhythm of steps, and the Model Y with its 26 recipe scripts. The car is pinned like the engine: `engine.mjs` brings `assets/cars/model_y` with the same lock, and a local edit fails the build. The number plate is Malibu's own picture and moved to `godot/regions`.

Saves, music, keys and traffic stay here. Players have trips in the old save format, and `flow.gd` knows one road by a single distance. [What moved and what did not](docs/atum-world.md#what-moved-and-what-is-still-only-here--23-december-2026).

Small differences: intermittent wipers no longer depend on the frame rate, the lamps go out when the arm has come back out of the window rather than at the key press, and rain is slightly cooler and darker because overcast light no longer carries sunlight off the ground.

Checks: the native suite in three parts, the 15 views before and after ([numbers](records/runs/engines/shared-car/views.txt), [pairs](records/runs/engines/shared-car/views.webp)) and the wet glass from the seat ([pairs](records/runs/engines/shared-car/wet.webp)). Fourteen views differ by less than 0.6 of 255 on average, rain by 2.7. A photograph taken in the running game was saved. Two old trial scripts, `driver_light.gd` and `rain_glass.gd`, measured parts that went with the hand-made car and could not run any more. They are gone, and their documents link to the last version. Atum World's side had an independent review with a follow-up, all findings fixed there.

Package 0.4.0 from before this change is signed and draws all 15 views on the mini in both quality modes (zip sha256 `23e5cdd8b2b8f6a9fefb7e9c0dc67aa0bddc1e01f17a09cbf67978aa275b91ce`). On the MacBook it drew the same 15 views in both modes, each within 1 of 255 of the mini's on average, and replaces 0.3.2 there. The save is unchanged. The old app and a copy of the save are in `~/Wanderlust-0.4.0` on that machine.

## The cabin its recipe builds · 23 December 2026

Branch feat/shared-car. Building the Model Y again inside Atum World gave the same body and a slightly different cabin: the shipped one was exported before the last edit of its own recipe. This one is the rebuild, now the shared asset, with a smooth trim along the rear doors. The nine car tests pass on it. The engine keeps the recipe and the files from here on.

## A real car, real sound and never stuck · 23 December 2026

Branch feat/real-sources, with Atum World's branch of the same name. The owner asked for real sources instead of hand-made parts, the Model Y as the default car built from pictures and specifications, a little invincibility on the road, and a fix for a torn corner by the door mirror. [Evidence](records/runs/engines/real-sources/README.md).

- Car: [a 2025 Model Y Performance](docs/godot-car.md) measured from 43 openly licensed photographs and Tesla's sizes. The torn corner belonged to the old hand-made one. The whole recipe is in `godot/vehicles/juniper`; the meshes rebuild identically in 43 seconds.
- Sound: [51 CC0 recordings](docs/godot-sound.md) replace every synthesised sound but the music. Steps, doors, wipers, food and passing cars were silent before.
- Road: [others are shoved aside, rails and walls are slid along, R always works](docs/godot-recovery.md), and the self-driving car plans its own way out before a fade is used.
- Petrol station: its road signs read backwards from one side. They now carry two faces, and flat lettering no longer shows through from behind.
- Start: the picture opens from dark once the car has something to reflect. It used to be black for the first frames.

Upstream in Atum World: measuring and modelling cars from photographs, finishes and glass, reflections of the surroundings, contact, the way back into a lane, and recorded sound. Kept here: this car's measurements, the recordings and their recipe, and when to rescue the player.

Tests that measured the old car's own parts were retired with it. `coachwork`, `sealed`, `boarding`, `window`, `wipers`, `vehicle_lights` and `mirror_dip` hold the new one. `recovery`, `sound` and the engine's `anka_*` tests are new.

Sources considered and not used: ready-made car models, because the free ones that allow redistribution were of the wrong car or older. Photographs carry the measurements only and are in no build.

Found while looking closely: the engine's screen-space bounce light left dark specks on the cabin's lining, so it is off at the wheel, where the light is traced anyway. The boarding test now lets a calf rest against the padded sill and nothing else.

Frame time: [1 to 2 ms more at the wheel, level elsewhere](records/runs/engines/real-sources/README.md#frame-time). It was 3.6 ms until the cabin's shader stopped working out every window twice.

Independent review: [eleven faults, all confirmed and fixed](records/runs/engines/real-sources/README.md#independent-review), the main ones a car that kept driving itself after the wheel was taken, and shoved cars passing through posts. Tests that skipped awkward starts now count every run.

Next: the owner is starting a second place, Hanoi. [What is still only here](docs/atum-world.md#what-moved-and-what-is-still-only-here--23-december-2026) moves into Atum World first. Then small props from scans, the man's seat height, the other cars on the road, mouths and expression, and the remaining browser activities.

## First playtest of the coast · 23 December 2026

Branch feat/playtest. The owner played 0.3.1 and listed what looked, moved or stuttered wrong. [What was wrong, what replaced it and what it is based on](docs/godot-playtest.md), with [evidence](records/runs/engines/playtest/README.md).

- Sky: two drifting cloud decks from CC0 photographs, lit at their own height, and the violet dusk.
- Sea: ripples averaged below a pixel, body colour read from photographs, hills that hide the sky behind them.
- Pier: benches, rail lamps and boats from photographs and published dimensions. Boats ride the drawn waves.
- Car: [captured motion for getting in and out](docs/godot-boarding.md), eased steering, thumbs along the rim, a cabin lit only through its glass, working indicators.
- Café camera: feels ahead of a turn. Pressing a key at the counter no longer jumps the view.
- Controls from the browser game: coffee, water, snacks, horn, indicators, headlights, photos and a key guide.

Upstream in Atum World: cloud decks, twilight, water surface, hulls, vessel mirrors, follow boom, props, hand-held things, lens cutting, interface, window light. Kept here: the waterfront's measurements, key choices, boarding motion until a second car needs it.

Tests changed because the game did: the pier bench stands 1 m further in, saves gained `serving`, dusk has one curve instead of a trial, and the counter test now lets the view settle as play does. `check.mjs --only NAME` runs one test. The boarding test is split by character and may take four minutes on a busy Mac.

Independent review: eight findings, all confirmed and fixed, the main one an older pier save that trapped the player on a moved bench. Assisted departures now [wait for a gap](docs/godot-traffic.md#pulling-out--23-december-2026) instead of locking with a passing car.

Still missing from the browser game: surfing, fishing, bicycle, sit-down meals and roadbook. Open: a door post can show for a frame or two when spinning in the café doorway, fingers touch but do not wrap the door handle, and the car's outside is plain up close.

## Getting in and out of the car like a person · 23 December 2026

Branch t3/car-boarding-motion, from feat/sharp-picture. The owner said the motion still looked off. It twisted both legs out together, and getting in was that played backwards. Papers and two public clips show people lead out with the left foot, lean over it, and bring the left foot in last. The native game now does that, with [separate clips for each way](docs/godot-boarding.md) built on captured MIT motion. Exit takes 4.2 s and entry 4.8 s, up from 2.48 s, close to the footage. [Before and after](records/runs/engines/boarding-motion/README.md).

The car's opening is data in `lab/vehicles/juniper.json` and the choreography is data in `godot/people/boarding.json`. A changed car baked for both characters without code changes. A real second car will still need its own keys.

The boarding test now also checks planted shoes, the left hand on the door, jumps between clips and skin through the car side. The last two caught real faults, now fixed: a 7 cm drop at the start of entry from a leftover body scale in the bake, and a right leg that cut through the rear door for about 0.15 s. Seven other tests wait longer because the motion is longer.

Checks: native suite in three shards. 114 of the 125 `npm test` commands pass. The other 11 need a Playwright browser this Mac does not have and were not run. Merged into feat/playtest.

Upstream: nothing yet. The solver, clip converter, opening data and ground correction are candidates once a second vehicle uses them. Open: fingers touch but do not wrap the handle, pf's right hand floats near the wheel late in entry, pm bows low getting in, and the browser game keeps the old motion. Next: the owner plays it, then a Mac package.

## Sharp picture on Retina, and a new MacBook build · 23 December 2026

Branch feat/sharp-picture, stacked on feat/people. The Mac app had drawn one pixel for every four on a Retina screen. It now [fills the panel](docs/godot-sharp-picture.md) with MetalFX for an additional 1.8 to 3.5 ms in four full-quality views, through Atum World's new `display/` module. M3 0.3.1 with the café light, people and this work is installed on the MacBook beside M2. [Evidence](records/runs/engines/sharp-picture/README.md).

Corrected MacBook offscreen means ranged from 19.6 to 29.0 ms at full quality and 12.1 to 21.9 ms in Economy with other work running. The driver's seat was slowest.

Independent review found a mixed-display sizing and rendering regression. Atum World b845931 fixes it and corrects median and p95. It is published and pinned here. A clean build with the signed Mac export passed the native suite, 116 npm checks and the 15 views in both tiers. The 0.3.1 package on the MacBook predates the fix, which matters only with a second, ordinary monitor. The next package carries it. [Review evidence](records/runs/engines/sharp-picture/README.md#independent-review--23-december).

Edges, after the owner played 0.3.1: the upscaler had sharpened stair steps on rails and sea glitter. Full quality now uses 4x multisampling and SMAA, Economy 2x and SMAA, for 1 to 3 ms on the mini. Atum World's panel turns SMAA on by default. [Comparison](docs/godot-sharp-picture.md#smooth-edges). Hidden windows and people are merged on main.

Driver's seat, investigation only: a frame averages 23 to 25 ms on the mini and [the tested mirror and cabin changes gave small or inconsistent savings](docs/godot-sharp-picture.md#where-the-drivers-seat-goes). An earlier note here blamed 8 ms on the sun in the mirrors. The timer had counted two frames as one. Atum World's new `lab/pace.gd` fixes that, the two affected tools use it, and the main Retina modes were measured again.

Upstream: the fitting rule, its tests and the export trap. Kept here: the window size in points and the build check. On macOS, Godot uses the maximum display scale at launch even after moving to a different display. The Mac build guard now parses staged settings and checks the named preset. The scene study samples counters after timed draws. The HUD and gameplay input are unchanged.

Next: the owner plays 0.3.1, landing in order (#10, #54, hidden window, people, this), then checking rare long frames on an idle MacBook, then mouths and expressions.

## Skin, hair, eyes and aprons · 23 December 2026

Branch feat/people, stacked on fix/hidden-window. The players, café staff and pier locals have [skin, hair and eye shading](docs/godot-people-look.md), and staff wear cloth aprons. Normal maps on every person had pointed about 90 degrees the wrong way because the importer invents tangents. Cost on the M2 mini is 1.1 ms with a face filling the view and 0.6 ms on the pier. [Evidence](records/runs/engines/people/README.md).

Upstream: the shading, shade bake, garment cutting and map tool are in Atum World's `people/`, with tests on two bodies in different frames and units. Kept here: the atlas outlines, the apron's shape and the cast. A second game with its own characters needs only its own recipe. A second garment that must swing would justify cloth motion upstream.

Checks: native suite in three shards, 116 npm checks, 15 standard views, 14 portraits in full quality and Economy, rendered people checks on Metal. Not packaged.

Open: hair silhouettes, mouths and expression, swinging cloth, back-lit ears. Next: land in order (#10, #54, hidden window, people).

Independent review fixed a shader that did not compile on Compatibility, apron adjustments on guests, stale character bakes and 17 unused textures. Belt weave followed. The engine is pinned at 5843fce, the game rebuilt from clean and every check above repeated on it. [Review record](records/runs/engines/people/README.md#independent-review).

## M3 on the MacBook and hidden windows · 22 December 2026

The [M3 package](records/runs/engines/m3-package/README.md) is rebuilt with the sky, mirror and room work, tested on both Macs without a Metal timeout in either quality mode, and installed on the MacBook beside M2 with its own saves. Portrait captures then exposed black ground after a [hidden window](records/runs/engines/hidden-window/README.md). The fix is in Atum World on fix/hidden-window, stacked on feat/bounce-light, and pinned here on fix/hidden-window. #10 and #54 wait for the owner's approval.

Next: land the room light, then this fix, then people, starting with the player and barista.

## Room light at the café · 22 December 2026

Branch feat/cafe-light. The café and its canopy have [bounced light, real lamp levels and an adapting eye](docs/godot-room-light.md). The system is new in Atum World and the café is one data record. The bounced light costs under 1 ms, the 20 lamps about 3 ms indoors on the M2 mini. [Evidence](records/runs/engines/room-light/README.md).

Upstream: `bounce.gd` and `room.gd` in Atum World, plus `local_level` in the light rig, converted glass and detail layers, and the lossless cloud rule from the last entry. Kept here: the recipe, mean colours of the baked materials and the choice of which signs are print. A second café visible at once would justify moving volumes between rooms. Godot's VoxelGI was tried first and rejected with measurements in the engine notes.

Checks: native suite in three shards, 116 npm checks, 15 standard views and an Economy run, rendered form factors on Metal. Not packaged. The packaged M3 app (WindowLight-e68e5ea) is no longer on this Mac and must be rebuilt from Git before the MacBook test.

Review found Economy still using the room solver. Both Economy and `--no-bounce` now keep two lamps on Forward+, verified offscreen alongside Compatibility. The engine fix for stale daylight on return is pinned at c6f2bfe. Native suite, captures and rendered form factors passed again. [Open points](records/runs/engines/room-light/README.md#independent-review). Next: landing, a fresh package, then people.

## Clear sky and working mirrors · 22 December 2026

The blocky daytime sky came from lossy colour in the cloud map, which the shader reads as thin cloud. The native map is now lossless and matches the CC0 original. The black rear-view mirror was a stale first frame held by the capture harness, not a broken mirror. [Evidence and limits](records/runs/engines/mirror-cloud/README.md). All 15 views passed on Metal. The new `godot/tests/cloud_map.mjs` rejects a lossy map and runs in `npm test`.

Upstream decision: the rule that a saturation-keyed cloud map must be lossless belongs in Atum World beside `set_clouds`. It goes into the next engine change with the café light work. The map itself stays here as Malibu's sky.

Open: identical runs of the Carbon Beach view differ by about 4%. Find the cause before trusting small differences between sessions. No package or installation yet.

## Landing the stack · 22 December 2026

The owner approved consolidating both draft stacks. Atum World #9 merged to engine main with its history intact, so the pinned revision c0286f0 is now reachable from origin/main and `node godot/engine.mjs landed ../anka-world` passes. The Wanderlust stack was linear, so #51 carries every earlier layer plus the public CI workflow from #29. The superseded drafts close without separate merges. gitleaks scanned both unmerged histories with no findings.

Landing is not a release. No app was installed or published. The Balanced Metal timeouts, the opt-in twilight curve and the missing package for the renamed pin remain open. Fable reached 99% of its weekly quota, so the owner approved Opus as visual lead, with Astra reviewing each assembled batch.

Local regression on the merged tree: 115 of 124 `npm test` commands passed in three parallel lanes. The other nine need a Playwright browser that this Mac has never had, so they had not guarded any layer of the stack. The first one ran for nine minutes under heavy swap without finishing. CI now runs all nine as parallel jobs on free hosted Linux runners.

Next: test M3 on the 16 GB MacBook Air, then fix the black parked mirror and the blocky sky above the pier. After that improve bounced light and materials at the café, and bring people forward.

## Atum World · 22 December 2026

[Atum World](docs/atum-world.md) is the physical simulation foundation for Atum. The GitHub repository retained its ID and owner. Its local folder and Godot resource namespace remain unchanged. The candidate pin in godot/atum-world.lock.json is c0286f0 on feat/atum-world. It had not landed on engine main at that point. Standalone and offline pin tests passed. No engine runtime or save data changed.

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

## Initial M3 dusk hand-over study · 22 December 2026

Asked whether the measured fall of the picture from 79 to 52 between 18.2 and 18.3 is a discontinuity, physics or an art curve, on CPU only while the Mac was swapping. [Findings and candidate](docs/godot-dusk.md), [evidence](records/runs/engines/dusk-study/README.md).

Decisions: diagnose with the real rig headless instead of a port, so the test cannot drift from the code. Keep the old hand-over as profile value 1 and the addon default, so existing profiles are untouched and Metal can compare both. Change only the hand-over, not the sky, sun or exposure. Leave the uneven sample-to-sample fall of the model sky alone, because its fix belongs in the GPU table as well. Prototype in the vendored addon only; `~/anka-world` untouched.

Verified: `anka_dusk` 26 checks in two regions, `anka_lighting` unchanged and passing, two deliberate faults caught. Not verified: any rendered frame, the native suite, `visual_light`, the build, `npm test`. `node godot/engine.mjs` fails by design. The twilight illuminance reference was not traced to a publisher. Committed locally only. Next: the Metal checks listed in the note.

## M3 window lighting validation · 22 December 2026

The [street lighting build](docs/godot-window-light.md) uses Anka World e68e5ea. Review found dim red-biased emission. The corrected sRGB conversion passed the warm Metal fixture and engine CI. [Package results](records/runs/engines/window-light/assembly.log) include 15 valid enabled views. Hold for isolated validation. Different control frames came back black on repeat, Metal reported a fence timeout and the traffic matrix ran out of time. Heavy swap activity coincided with these failures. Cause unknown. Recheck under lower load before more visual work. No laptop installation or release.

## Initial window light experiment · 22 December 2026

An audit of 108 offscreen Metal frames of the signed-off architecture build, on foot and from the road from 14:00 to 21:00, chose one defect: lit rooms lit nothing while shadowless entrance lights leaked through plinths, fins and planting. [Window light](docs/godot-window-light.md) adds `window_light.gd` to the vendored architecture module and a `shadow_range` to the entrance lights. The adapter passes the room seed the glass shader already uses, so the street is lit by exactly the windows that glow. Energy is the measured pane radiance times area over π, checked on Metal against the form factor of a rectangle within 14 %.

Decisions: a cosine lobe instead of the engine's rectangle light, which cost about ten times as much per lit pixel; no shadows from window light, whose maps were redrawn every frame at about 9 ms; cached omni shadows for entrances, which cost nothing measurable. The first build read the baked pane colour and lit the street from dark windows, which the adapter test now guards.

Verified: day views identical, the switch identical in 24 views, no added step in 164 moving frames, costs in [cost.md](records/runs/engines/window-light/cost.md), two recipes 680 m apart plus a moved and turned fixture, six deliberate faults caught, native suite and build exit 0. Not verified: nine browser steps that need an uninstalled Playwright browser, the signed package, the six-view study, other hardware, shimmer at display rate. Committed locally only. Next: upstream the three addon files, refresh the pin, re-run `godot/architecture.mjs` on the generated project, then judge soffit tint and shadow edges on the laptop.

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

## Golden slice playtest · motion, contact and light · 21 December 2026

A hands-on pass after the MacBook Air report on Studio-627598e. Reproduced on the Mac mini M2 with real key events at capped frame rates rather than fixed 60 Hz samples: 20 clip changes in 1.9 s of steady walking at 55 fps, run speed between 3.98 and 8.03 m/s frame to frame, a 3.14 rad turn in one frame, and a rigid car that stopped dead from 34 m/s on the kerb line. The orange pool was 86 additive lamp washes exported without a blend mode. The sunk feet were a 7.1 cm rule under a 10.4 cm slab, and up to 21 cm on the ocean sidewalk.

Review follow-up on Godot 4.7.2. At station 15120.1, offset 7.98 m and 24 m/s, the forward dot rounded to 1.000000119 on a parallel graze. The resulting negative square root made speed and suspension non-finite. Clamp the dot to [−1, 1] before calculating contact loss. The new case in the headless locomotion suite failed before the fix and the suite passed afterwards.

Fixed in shared modules: `stride.gd` and `chassis.gd` port the browser's own constants, `Game.advance` replaces the physics tick, `godot/footing.gd` bakes the drawn walking surface at build time, and lamp washes are additive and night-only. After: no clip change in steady walking, run spread 0.0003, 0.133 rad a frame, jump 0.41 m standing and 0.52 m running with a crouch and tuck, a 7° kerb graze costs about 6% of speed. 1,500 probed foot positions: none under the drawn surface. `node godot/check.mjs` passed in full with `locomotion`, `avatars`, `lamp_glow` and `footing` added. Decisions, limits, real-photo proxies and unresolved items are in [the pass notes](docs/godot-motion-feel.md); evidence in `records/runs/engines/golden-slice-motion`.

Not done: car ride height on drawn ground, collision for low objects, the launch hitch, a matched browser capture, any review of driving footage. Not pushed, at the coordinator's instruction.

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

## 20 December · Native material and light pass

Retained existing surveys, motion and saves. Added weather response to asphalt, paint and concrete, surface detail on walls, foliage transmission, wet strand highlights and indirect lighting. Rendered 15 Metal views and checked material bindings and both lighting modes. See [limits and reproduction](docs/native-light.md).

## 20 December · Driver glass fit

Integrated the cabin-only pane extension. The [geometry checks](docs/godot-glass-clearance.md#assembly-checkpoint) covered 67,728 projected pixels with zero predicted trim conflicts. Both window directions and eight withdrawal cases passed. Combined Metal and review remain open.

## 20 December · Owner requests at 17:00 ICT

The 02d517f local package and web assets passed verification. Started [driver window clearance](docs/godot-visual-parity.md#driver-window-clearance). The expanded baseline passed both drivers at two stops. No runtime or player data changes. See [remaining gaps](HANDOFF.md).

## 20 December · Cabin rain package

Opus cleared 02d517f. The [combined tests](docs/godot-cabin-rain.md#assembled-cabin-rain--02d517f) covered all six additional panes, the front sweep, accumulated travel, 15 packaged captures and driver exits. The wet trip reached the pier with three gaps over 100 ms, worst 584 ms. No browser or save changes.

## 20 December · Owner requests at 15:30 ICT

Verified the c38abf1 archive, signature, 15-view report and private release files. Started [cabin rain and motion](docs/godot-visual-parity.md#cabin-glass-in-motion). The travel calculation passed a ten-minute simulation and both wiper suites. Shader integration, Metal and review remain open. No new package or profile changes. See [remaining requests](HANDOFF.md).

## 20 December · Wet windshield package

Integrated the exterior rig with the refracting pane. Opus cleared 6b606fb. Expanded depth protection to 8 cm and reran all native gates, including the [wet drive and pixel checks](docs/godot-rain-glass.md#combined-package--c38abf1). Both sites passed the exterior sweep and return comparisons. The 435 ms pause is unresolved. No browser release or save changes.

## 20 December · Windshield refraction checkpoint

Integrated c005d5a. The [repeated two-stop Metal checks](docs/godot-rain-glass.md#coordinator-rerun) passed. Median wet frame intervals increased by about 0.8 ms. Exterior motion and assembled validation remain open. No release or save changes.

## 20 December · Owner requests at 14:00 ICT

Verified the signed 15ac1fa build and browser assets. Began the [wet-weather pass](docs/godot-visual-parity.md#wet-weather-comparison). The timing script passed syntax only. No new runtime, package or save changes. The [backlog](HANDOFF.md) tracks remaining gaps.

## 20 December · Ridge visibility package

Integrated the road clearance and per-fragment depth change. The [assembled evidence](docs/godot-ridge-visibility.md#combined-mac-comparison--15ac1fa) covers independent review, all 15 app views, ordinary and tagged turns, surf, and dry arrival. One 540 ms stall remains unexplained. No browser release or profile changes.

## 20 December · Owner requests at 12:30 ICT

The [ridge follow-up](docs/godot-coastal-depth.md#ridge-visibility-follow-up) preserves all indexed geometry and adds the road offset for visibility work. The current release is unchanged. See the [backlog](HANDOFF.md) for remaining parity gaps.

## 20 December · Coastal depth package

Opus cleared 1306c08. The [native comparison](docs/godot-coastal-depth.md#combined-coastal-package--1306c08) passed 15 captures, both surf checks, native regression and pier arrival. The real-time run had a lower p95 but a higher worst frame than the previous build. Recorded the additive fill and possible far-object occlusion. No browser or save changes.

## 20 December · Ridge depth checkpoint

Integrated af8918b and registered the Pacific survey check. The [coordinator rerun](docs/godot-coastal-depth.md#coordinator-rerun) reproduced both coastal improvements and surf motion. No package, browser or save changes.

## 20 December · Owner requests at 11:00 ICT

Visual parity remains partial. The 8fe2a3a comparison and private web entry passed rechecks. Started [coastal depth](docs/godot-visual-parity.md#coastal-depth) with separate near and distant sample regions. Preserved the existing report output and verified all 15 baseline views. No runtime or player data changes. The [backlog](HANDOFF.md) tracks stalled work.

## 20 December · Pier thread trace

Matched [crew entry intervals and Godot stack samples](docs/godot-crew-activation.md#one-traced-wet-drive) to swap and file-backed faults on one thread. The single instrumented wet drive reached the pier with two Metal fence timeouts. Earlier pauses remain unattributed. No runtime or package change.

## 20 December · Pier resident activation

Retained [the investigation](docs/godot-crew-activation.md) and registered both entry scenarios. The expanded native suite passed with matching poses. Thread waits remain unattributed. The signed game, browser and saves are unchanged.

## 20 December · Night driver and mirror package

Opus cleared 8fe2a3a. The [assembled comparison](docs/godot-driver-light.md#combined-mac-package--8fe2a3a) includes the signed app, native suite, 15 captures, both drivers and 12 mirror cases. Repaired outdated timing hooks. The wet run reached the pier with three pauses over 100 ms, two during crew updates. The browser and save formats are unchanged.

## 20 December · Driver lighting checkpoint

Integrated ea02181 and added standard light and character layer checks. The [driver trial](docs/godot-driver-light.md) measured night hand brightness of 58.8 against 60.7 in the browser. Outer fingers remain warm. The previous package and browser remain unchanged until combined verification and review.

## 20 December · Owner requests at 09:30 ICT

The visual port remains partial. Verified the b42c824 app and web release, retained the other 13 native frames and reproduced the report and gallery. [Night detail](docs/godot-visual-parity.md#night-detail) is next, targeting the hands and mirror reflections. The [backlog](HANDOFF.md) records the remaining visual and gameplay gaps. No release or profile change.

## 20 December · Cabin lighting package

Assembled mirror glass and cabin lighting at b42c824. [Comparison and timing](docs/godot-interior-light.md#combined-package--b42c824) cover the independent review, app signature, 15 views, rendered mirror and exit checks, two reverse runs and the sampled trip. The night maximum was 391 ms. The updated exit test cleaned up without the initial warning. No browser release or profile changes.

## 20 December · Partial mirror visibility

Integrated 838d605 on the cabin lighting branch. The [isolated assembly rerun](records/runs/engines/mirror-glass/assembly.log) confirmed five updates over twelve frames for six partial views with at most one normal refresh each frame. The original cabin optics check passed. Combined Metal verification and review await the interior lighting change. No package or browser changes.

## 20 December · Owner requests at 08:00 ICT

Visual parity is partial. Verified the signed c31f636 Mac build and private browser files. Started the [interior and mirror pass](docs/godot-visual-parity.md#cabin-follow-up) and added an explicit prior-build option to the gallery and measurement tool. The default report remains identical. No player data or runtime changes this sweep. See the [backlog](HANDOFF.md) for stalled work.

## 20 December · Visual comparison package

Integrated the canopy and cockpit pass, then refreshed the actual source maps twice. Opus cleared ef2b322 with three nonblocking observations. Corrected V orientation, kept vehicle lights active during arm withdrawal and added the tests to the standard runner. The [final c31f636 comparison](docs/godot-visual-parity.md#packaged-results) includes all 15 native frames, six matched reference pairs and four moving reverse trials. The browser game and save formats are unchanged.

## 20 December · Native lighting and terrain

Integrated browser terrain layers, lighting and vehicle lamps. [Metal comparison](docs/godot-visual-parity.md#lighting-and-terrain-trial) covers six fixed poses. The instrument light now follows day and night and only affects cabin geometry in driver view. Material integration and final performance checks remain open.

## 20 December · Visual parity baseline

Retained all 15 nonblank pre-change frames, added a previous-native option to the comparison gallery and checked six browser pairs. Began porting the missing projected low beam and interior bounce. [Verification and remaining gaps](docs/godot-visual-parity.md) include the dark cabin and overly bright apron. This is a source checkpoint only.

## 20 December · Offline music package

Integrated 7b69ff4 with the controls and registered the music bake and tests. Opus cleared 6f45de0. [Mac verification](docs/godot-music-controls.md#mac-comparison-at-6f45de0) includes the full native suite, exported pack stereo checks and the repeat gallery. Three black first-run captures, Metal fence timeouts and stalls remain unresolved. The web release and trip format are unchanged.

## 20 December · Cabin controls checkpoint

Integrated the input and dashboard portion of 6433503. The key-event and mirror tests passed at both sites. [Playback verification](docs/godot-music-controls.md#integration-checkpoint) awaits the audio node. No browser or release changes.

## 20 December · Owner requests at 06:30 ICT

The zero-loss port remains partial. The reverse visibility work is built locally and reviewed. The [original music](docs/godot-parity.md#offline-cabin-music) is next in the opening trip. Audio and controls are underway. The [remaining gaps](HANDOFF.md) are unchanged. The previous app and browser release remain independent.

## 20 December · Reverse visibility package

Integrated 5b72832 with 7166707. Opus cleared 9e52bd1. The [combined replay](docs/godot-parking-motion.md) passed all four moving trials and two exterior camera cuts. The signed app launched with 15 views. An earlier 635 ms activation pause did not recur and remains unexplained. No browser or save format changes.

## 20 December · Side mirror preference

Integrated 71862e9 and registered mirror tilt in the native suite. [Headless verification](docs/godot-mirror-dip.md#integration) passed, including separate process persistence and capture isolation. The shipped display settings reproduce eight updates per 12 moving frames. No browser or package change.

## 20 December · Owner requests at 05:00 ICT

Astra capacity returned. Restored the signed editor to the release volume and resumed [reverse visibility](docs/godot-parity.md#reverse-visibility) with two isolated builders. The previous ZIP, app signature, 15-view inventory, browser files and cabin lab passed rechecks. The other [parity gaps](HANDOFF.md) remain stalled. No gameplay, save or public release change in this checkpoint.

## 20 December · Owner requests at 03:30 ICT

Restored access to the existing [Mac and private web builds](docs/godot-parity.md#restart-recovery) after reboot. Verified the Mac signature, digest and retained view inventory, plus the live entry, JS, CSS and icon against dist. Browser cabin tests passed. No worker or review is pending. Native parity remains partial. New work on moving reverse, low light and the other [open items](HANDOFF.md) remains stalled while the Astra weekly allowance is exhausted.

## 20 December · Owner requests at 00:30 and 02:00 ICT

The native port remains partly built. The [rear camera](docs/godot-parking.md) is available locally. Rechecked the archive, signature, 15-view inventory, browser entry and cabin lab. No pending worker or review. The next moving and low-light checks are stalled with no weekly Astra allowance remaining alongside the remaining cockpit, visual, activity and save gaps in the [backlog](HANDOFF.md). No new runtime, player data or deployment changes.

## 19 December · Native tailgate camera

[Reverse display](docs/godot-parking.md) at ab80f37 passed 252 selector comparisons, independent Opus review, the native suite, a signed Mac launch and 15 standard captures. Two stationary timing checks also cover a dark rainy pier. No changes to browser gameplay, save format or release. The local archive is separate from the previous builds.

## 19 December · Owner requests at 23:00 ICT

The zero-loss Godot port is partly built. The [window](docs/godot-window.md) and [windshield](docs/godot-wipers.md) are packaged locally and the isolated performance checks ended without a confirmed cause. The [reverse display](docs/godot-parity.md) is in progress. Other cockpit controls, activity coverage, exact visuals and save interoperability remain open. The browser is live and unchanged. See the [backlog](HANDOFF.md) for deferred rows and the PR stack.

## 19 December · Native thread sample

The [final wet drive](docs/godot-wipers.md#thread-sample) reached the pier without reproducing the pause in the sampled stretch. No evidence supports a location-specific fix. This closes the diagnostic pass with intermittent stalls still open.

## 19 December · Native update timing

The [staged probe](docs/godot-wipers.md#wet-update-timing) measured five gaps over 100 ms in two wet M2 drives. Three spent most of their time outside scene and game updates, one inside people and one inside streaming while adding r61. Both trips reached the pier. No runtime or player data changes.

## 19 December · Native drive timing

The [pause probe](docs/godot-wipers.md#matched-pause-probe) now records station and frame timing across process and draw signals. Dry and two wet M2 trips reached the pier without reproducing the 667 ms gap. The wet repeat stalled twice near the pier, mostly between process and pre-draw. No runtime or player data changes.

## 19 December · Windshield package

Integrated da1c6bb over the window fixes and kept the rain and blades live through both arm withdrawal poses. The [verification notes](docs/godot-wipers.md) cover the 46 reused cockpit parts, browser timing vectors, saves, matched Metal frames and independent review. The signed Mac comparison launched from the extracted archive and captured 15 views. No browser code, release or save changes.

## 19 December · Window package

[Native checks](records/runs/engines/window/release-checks.log) passed with regenerated people clips. The signed 718e0bf Mac comparison launched on Metal and saved 15 views. The browser cabin check passed against unchanged Three.js sources. No public release.

## 19 December · Window review and exit camera

Opus cleared 4b9f53b with two visual concerns. The exit test reproduced a premature switch to the exterior car. [The corrected scene](docs/godot-window.md#exit-from-the-window-poses) now keeps the cockpit and mirrors through arm withdrawal and fixes pane tint crossing the pillar. Both drivers passed the four withdrawal cases and the 22 camera checks. No gameplay, save or web change in this follow-up.

## 19 December 2026 · Native parity at 21:38 ICT

The owner’s zero-loss port request remains open. Boarding is packaged and the [window build](docs/godot-window.md) is tested but held for independent review. The next isolated task addresses windshield rain and wipers without touching browser gameplay or real saves. Additional activities, cockpit controls and portable saves remain open. See [handoff](HANDOFF.md) for the PR chain and deferred work.

## 19 December 2026 · Native window and driver contact

[Driver window and matched frames](docs/godot-window.md) cover the moving glass, sill and cross-wheel grips, camera and v1 continuity. Reused the cabin solver and cached door. Full native checks, the M2 pass and eight earlier saves passed. The largest sampled hand-to-rim gap was 1.49 mm. During withdrawal skin reached 8.19 mm below the trim top. Shoulder deformation remains visible. Coordinator owns review and packaging.

## 19 December 2026 · Native boarding package

[Release checks](docs/godot-boarding.md#release-verification) cover the regenerated character data and packaged Metal views. Opus fixed the rail-side entry case. A separate previous-version save confirmed stale jump velocity also locked the driver in. The loader now clears that velocity only for a driving save. The full native suite and targeted browser door regression passed. This is a local Mac comparison only. No change to the private web game or earlier packages.

## 19 December 2026 · Native boarding review

Review of 0980ac4 found that an earlier v1 save on foot beside a rail could not get back into the car, because the new door swing check also applied to entry. [Boarding](docs/godot-boarding.md) now keeps the original immediate entry when the handle is reachable but the door cannot open. The save written by the earlier scripts and a new headless case cover it. Sampled live traffic and 16 assisted arrivals showed no other blocking fault. Rendered comparison and packaging remain with the coordinating session.

## 19 December 2026 · Native boarding

[Measurements and matched frames](docs/godot-boarding.md). Reused browser door, seat, foot and grip data and both Rocketbox defaults for a reversible F transition. The native simulation holds the car through the approach and door swing. A mid-motion save restores the destination with the same cup. Native checks, the rendered Moonbucks to pier drive, repeat people export and Node handling passed locally. Minimum sampled roof clearance was 7.93 cm. Exact handle contact and continuous clearance remain open. The installed Mac comparisons and browser game are unchanged.

## 19 December 2026 · Second native Malibu comparison

[Verification and fixed views](records/runs/engines/native-parity/README.md). Opus cleared 52fbec8. The packaged runtime combines native passing, brake lights, two-phase shoreline rendering and a paid Moonbucks handover. The browser suite and native checks passed. The separate Mac app launched through Metal. The real-time drive completed with no callback over 100 ms. The earlier app, private browser build and save formats remain available. No full-game parity claim.

## 19 December · Native shore and traffic integration

[Both wave phases](docs/godot-shore.md) now have matching browser inputs for the pier and Carbon Beach. The rebuilt project passed lamp direction, braking and a rendered 2,260 m drive to the pier. These are local checks before the combined review. The prior application and browser edition remain intact.

## 19 December · Native traffic integration

Integrated the [native passing planner](docs/godot-traffic.md) and added it to the standard native check. All 4,000 traffic vectors, 80 arrivals and 954 manual handling vectors passed. Native restart, old saves, avatar and beach checks passed on a separate test profile. The new signal material still needs a fresh export and Metal verification with the other parity work. No changes to the browser game or existing native app.

## 19 December 2026 · Owner requests at 20:05 ICT

The owner’s zero-loss Malibu One port request remains open. The native comparison was verified locally on M2, and the web deployment was preserved. The new batch targets the wet-sand mismatch, traffic passing and the café handoff. The [backlog](HANDOFF.md) records open gameplay, performance, visual and profile limitations, the inactive merge stack and the next verification gate. No public deployment or new spending.

## 19 December 2026 · Native Mac comparison delivered

The [comparison record](records/runs/engines/malibu/README.md) captures the universal Mac app on Apple M2 after review. The final package includes the assisted turn fix, a regression for toggling traffic around the player, a compass icon from the existing browser asset and startup preparation of all 175 static sections. The timing trial took 8.95 s for section preparation, and the release capture took 11.31 s. Peak memory footprint in the timing trial was 1.57 GB. No paid assets, hosting or new npm dependencies. Native controller, avatar, beach, payment and save tests passed. The packaged application launched through Metal, generated 15 frames and passed signature verification. Only the arm64 binary was exercised.

The unchanged browser source at 95a07e9 passed npm test, isolated Vite production build and network-disabled standalone driving. Bush Street tests initially lacked generated fixtures. Re-extraction and course generation in a separate output directory let both motion and course checks pass. The live browser build was not replaced. Remaining differences are listed in the native guide.

## 19 December 2026 · Native Malibu One review fix

Independent review of 0e01374..d317b8f found that T then G for a stop behind the car steered into the rail at speed. The assist began its U-turn before slowing, and the port's wider rejoining rule then straightened too early. 24 of 80 headless cases ended in "Path blocked". The native [assist](godot/malibu/motor.gd) now brakes in its lane and holds the arc until it can straighten without crossing the lane. All 80 cases arrive, across both directions, four stops, five starting speeds and traffic on or off. The [gameplay check](godot/tests/gameplay.gd) repeats one turn each way at cruise speed. The browser assist is unchanged.

## 19 December 2026 · Native Malibu One

[Godot project and reproduction](godot/README.md). Ported the 15,100–18,000 m corridor from the roadside branch and integrated the native engine lab from main. Desktop-native GDScript consumes source-derived glTF, motion, weather, reach and route data offline. Early driver views revealed the exterior dashboard instead of the detailed cabin, an inverted map outline and overexposed lights. The native camera now uses the cockpit mesh with live lenses, dashboard and a separate night balance. The headless driving, coffee, bench, charge, restart, actor and beach checks passed. Remaining parity gaps are listed in the build guide.

## 19 December 2026 · Station approaches and forecourts

Compared [Moonbucks and Tide Basket](docs/malibu-roadside.md) at bfde4bf, then reused the station frame, street lighting, signs and two bundled scans. Shared the existing steering, pump and charger offsets with paint, contacts and service. Twelve matched views covered Normal day and night and Light at dusk. The initial light pools left the player dark, so the centre strip now borrows the nearest street light. The first cable probe skipped the vehicle pose in hidden frames. Updating that pose during charging proved coupling on both approaches and in a third traffic run. The [visit log](records/runs/malibu/roadside/access.log), [coffee restart](records/runs/malibu/roadside/resume.log) and [inline sector run](records/runs/malibu/roadside/stream.log) passed. Focused Node checks passed. Local checkpoint only, pending coordinator review, full regression, build and release.

## 19 December 2026 · Queue release after independent review

Opus reviewed 06385e2..5812c02 and fixed one release blocker. A car that had waited in a queue for more than about 3.2 seconds requested recovery as traffic pulled away, because the queue time was charged against the shorter free-road timeout. [Separate clocks](docs/malibu-traffic.md#releasing-the-queue) now cover being held and pulling away. The new releases use the real cruise controller in both directions and fail with the old timer. Focused Node checks passed. No save, asset or dependency changes. The first suite was stopped when the reviewer changed the timer. On b14eef8 the streaming check, five-launch audio and save trip, npm test and production build passed. Both default drivers accelerated on the live site. The offline game accelerated and its Web Audio master measured nonzero, silent and nonzero when toggled twice. See the [release record](records/runs/malibu/coast-release.log).

## 19 December 2026 · Assisted overnight stops

Integrated f319c18 and shared the route clock between the forecast and simulation. The [two-way regression](docs/malibu-overnight.md) also completes the exact-budget stay. Rest stops, lodging, the morning opening and integrated Node tests passed. The assembled release passed review. Overnight results use modeled travel time.

## 19 December 2026 · Shore direction and pier sound

Integrated 06b685b and added a [browser channel check](docs/malibu-spatial-sound.md) for the actual foam bus at opposite benches. Node spatial, wharf, café and midway sound tests passed. The combined browser test passed after review.

## 19 December 2026 · Malibu One owner requests at 18:30 ICT

The owner’s “Go” remains open. Driving, contact, saves, mapped shore and streaming are live through 29ba04d. A [queue regression](docs/malibu-traffic.md) now passes locally in both directions. The next batch covers terrain and planting, directional sound and overnight hydration. Storefronts, lighting, street detail, the living town and hotel restart scenario still need work. Full real-time California playback must be isolated from other browser work. See the [backlog](HANDOFF.md) for integration status.

## 19 December 2026 · Malibu streaming and first draw

[Measured the ordinary Moonbucks to pier drive](docs/malibu-performance.md) from a9522ae. Building section 61, waiting on WebGL and constructing housing in fetch callbacks all contributed. The existing generators now prepare detached scenery on approach and finish at the original boundary, including on jumps. Three.js starts linking programs and uploading images ahead of first use. No new assets, packages or save changes. The fresh M2 comparison reduced the maximum gap from 534.5 to 131.8 ms, with p95 moving from 25.0 to 25.7 ms. Opus cleared 29ba04d. The separate streaming check and full npm test exited 0. The isolated repeat peaked at 154.6 ms with 28.1 ms p95. Production build, both live drivers and offline acceleration passed. Remaining work includes terrain swaps and the first pier draw.

## 19 December 2026 · Malibu One road fundamentals

**Malibu One · 19 December.** [Road replay and timing](docs/malibu-traffic.md) reached Fort Point with no recoveries and positive needs throughout. A real-time Moonbucks to pier run completed with 12 stalls over 100 ms on M2. [Counter and camera](docs/malibu-contact.md) passed in the assembled game. Opus cleared the assembled 3abb9b6 after reconnection. Full npm test, the five-launch restart, the beach walk, five shore views, production build and both live drivers plus offline acceleration passed on the Mac mini. Published to the private game link.

**Malibu shore · 19 December.** [Wet sand, foam and reflection study](docs/malibu-shore.md) on the existing tide field. The integrated beach walk passed after measuring the waterline crossing and waiting for the door. Terrain now uses 16 samplers at peak. Live with the road changes.

Wired the shared driver seat eye path into the first-person camera and integrated the clerk’s reach and release from b235cbd. The assembled cabin test passed both 121-angle sweeps, exterior return, wheel and drink checks, fallback and the two-item order with a single charge. [Views and limits](docs/malibu-contact.md).

[Long-drive service planning](docs/malibu-needs.md) uses the café restroom and revisits shopping plans. The [recovery trace](docs/malibu-traffic.md) identifies the original contact during a motel exit and a queued green light. Both changes reuse the existing driver, inventory and traffic models. The first replay passed both original stations without a recovery. A separate real-time Malibu lab retains the ordinary renderer and clock. Full-trip results and release status follow verification.

## 19 December 2026 · Continuous assisted drive from Dewey

**Full run and release.** [Evidence](records/runs/california/fort-point.jsonl) and [method](lab/north.md#one-continuous-california-morning--19-december-2026). The independently reviewed test reached Fort Point in one session over 461 miles with two steered recoveries. The next gameplay question is how to keep the last city leg from draining hydration and restroom comfort. WebGL was sampled throughout.

Every regression command passed on the 3328fcb game. Chromium failed capturing the roofline during npm test. The complete California test including screenshots and both remaining commands passed on Playwright’s default headless browser. The separate pier and Malibu restart labs passed. Production build, live acceleration with both defaults, a network-disabled standalone drive and a live Surfrider pin save and reopen passed. Later changes only add the optional California lab, its command, records and documentation.

### Earlier one-hour trial

The [new browser check](lab/californiaTrip.mjs) starts the ordinary first-run creator, then presses G once. It reuses the fixed-frame approach in the Malibu trip, the normal morning route, the game's checkpoint ledger and the terminal destination. The previous northbound checks isolate the controller with synthetic service and start the final approach separately. They remain useful for those narrower cases. No game, assets, dependencies, defaults or saves changed.

**Replay.** Use the [northbound commands and limits](lab/north.md#one-continuous-california-morning--19-december-2026). The [record](records/runs/california/assisted.jsonl) is from a single empty Chromium profile on the 3328fcb game. It omits the wrapper's lease ID. The earlier timing trial stopped after sampling route metre 34,321. Its first draw reported only the final film pass. The retained run counts all render passes and timestamps each event in the page. Both runs used the same 100 ms simulation step.

**Opening.** From 55.0 to 69.1 seconds the car waited at Pier Avenue. The traveler took a patio seat at 345.1 seconds and paid $20.13 at 362.8 seconds. The game pinned Fort Point and crossed the gateway at 870.6 seconds with 9,019.7 m driven. Comfort was already at zero. The car pulled in at station 1,043.57 m. The on-foot visit ran from 906.8 to 962.7 seconds and raised comfort to 98.71. By 1,000 seconds the car was driving at 38 m/s.

**Highway.** Two junction holds lasted 12.2 seconds at 73,712.75 m and 14.2 seconds at 76,086.75 m. At 3,400.6 seconds the traveler began the second visit at 77,843.53 m, plugged in at 3,410.2 and unplugged at 3,465.2. Charge rose from 58.99% to 100% and the wallet went from $59.87 to $56.37 during the visit. Boarding began at 3,470.3 seconds. No recovery, relocation or unplanned intervention was recorded. The 3,600-second budget expired while driving. The subsequent full run above reached Fort Point.

**Focused checks.** `node lab/californiaMorning.mjs`, `node lab/opening.mjs` and `node lab/restStops.mjs` passed. The timing trial and retained leg agreed at 11 events through 1,800 seconds on frame, station, mileage, battery, cash, needs and destination. The coordinator owns full regression, production build and review.

## 19 December 2026 · Morning coffee across browser restarts

Independent review reproduced the missing destination with the fix removed and verified profile switching and old saves. The separate sunset pier lab moved the player to the door after 20 frames (1 second), still seated during the 1.73-second rise. It now checks that standing finished before placing the player beside the car. The original boarding assertion passes. The restart lab walks the return route. Saving during an unfinished door animation can still leave normal resume at the previous stable position. Explicitly saving during a preview can replace the manual slot.

Quitting directly from **Save trip** could leave normal resume behind the manual slot. In Chromium the seat and two sips came back but the new Surfrider Beach pin was missing. The browser closed before the next 12-second save and the exit handler did not preserve that change. A successful manual write now calls the existing autosave path. Its normal-start and busy checks still apply. Later progress leaves the manual slot intact. Storage keys, snapshot format and legacy migrations are unchanged.

**Replay.** Open the main game with a fresh player. In Travel, fast travel to The dune trail to set the morning start, 105 m before Moonbucks. Use Hands-free to park at Moonbucks. Exit with F, walk around the front and through the centre aisle, press E, order one cold brew and pay. Pin Malibu Pier and stay at the counter for a full autosave interval. Quit the browser, reopen the same origin and walk back to the driver's door. Board with F and press G. The two stops are 2,254 route metres apart. At the pier exit, walk to the second pair of benches, sit with E, sip with 4 and pin Surfrider Beach. Save from Esc and quit immediately. Reopen, stand with E, try the opposite bench, walk back, board and press G. After the next autosave, try `?dream`, quit and reopen the main game. Expect the car at Surfrider. Use **Load trip** to repeat the return from the bench.

**Verification.** Run `dev-server run --name wanderlust-malibu -- npm run lab:malibu-trip`. [The lab](lab/malibuTrip.mjs) uses Playwright's persistent Chromium context with a temporary profile, one Vite origin and five sequential launches. It reuses the fixed-frame approach from `lab/afternoon.mjs`, steering via look and W between hand-authored waypoints. It checks door transitions, clearance, movement bounds and emergency relocation. Only the initial approach uses fast travel. No storage seeding, state edits or calls to the loader from the lab. [Run log](records/runs/malibu/continuity.log) includes the on-foot and seated comparisons. Profile, pier layout and stop checks also passed. Frame presentation is disabled. Visual contact, crash recovery, a hotel departure, charging and other browsers remain outside this check. Full regression, release build and review stay with the coordinator.

## 19 December 2026 · Hands after PR #4

The burger now tips down from the near side of the bun. Its contact point and the diagonal grip scale with the portion. Both default players' wrists bent 20° at the first bite, with a 1.9 mm mouth gap. The top of the burger was 74–75% down the driver view. The previous pm wheel pose could exceed 25° sideways with the other arm on the door. A slightly wider range of wheel grip angles brought that sample to 23°.

Packets and boxes come closer to the knuckles. The last thumb joint stays behind the edge while the pad reaches the far face. The seated box tips toward the player. A tip-only prototype reached through the box, so the lab checks the joint as well. The thin pinch and cigarette slot keep their existing poses.

In Pismo the surfer now takes the upper rail, the lead ends in a moving grip shared with scheduled walkers, and the angler stands close enough to rest on the cap and take the reel crank. The Gardens paddle needed no pose change. On Santa Monica Pier the player's cast now pivots on the lower hand. Across the six game views the largest palm-to-mesh gap was 6 mm. [Views and limits](lab/people.md#19-december-2026--food-and-shore-gear-after-pr-4) and [local checks](records/runs/people/remaining-hands.log). Full regression, release build and independent review stay with the coordinator.

## Public development CI · 21 December 2026

The first GitHub Actions workflow uses a standard Ubuntu runner on pull requests, pushes to main and manual dispatch. It skips private repositories, uses a read-only token, persists no checkout credentials and uploads no artifacts. The pinned actions set up Node 24. Actionlint and a clean local run passed handling, actions, shoreline, ocean, game data validation and Vite compilation. This is a smoke suite. It does not exercise Metal, browser interaction or the offline release packager.

The private backup script keeps its visibility check. Use feature branches during public development. Return visibility to private at the owner's launch decision. Copies already made can remain public. No license change is included.

## Engine Lab · native and browser field test

The optional [Bush Street lab](lab/engines/README.md) now runs a timed hotel sweep, lobby walk, downhill drive and animated crowd in Three.js, Godot Web and native Forward+. Its native controller supports a separate hands-on trial. The two M2 sweeps share the time-indexed camera, car, animation and lighting inputs. A native repeat checks sustained performance and the browser reads the resulting JSON. The main game remains in Three.js.

The lab exports three existing Rocketbox characters directly to avoid duplicating the hidden stand-in rig, and reuses the hotel's district geometry and Model Y. [Verification and fixed views](records/runs/engines/field/) cover both WebGL paths and the native viewport through 1440p. Mac hardware results are pending. This finite block leaves world streaming, traffic and production driving physics for a future decision.

## Review · changing grips and loading at the wheel

Changing straight from coffee to a packet let the round grip's tilt shrink the next grip's palm normal. After 60 frames the default woman's hand was 16.8 cm off the packet. Only round grips now blend that angle. The first-look check measures a unit wrist rotation and less than a millimetre of error after the same switch.

An avatar arriving during a bite could stop the game because food placement read the lips before the first seated pose. The driver now sits before placing food and uses the cabin target if the model has no lip joints. The cabin check starts chips on Custom and switches to each default character mid-action. Both passed, along with the missing-avatar fallback.

## Hands · everything else a person holds

Held coffee and water were solved on the avatar's own arm; everything else still went through the hidden rig. A carried packet was pierced by the hand, a lunch box poked from above, a chip and a cigarette covered the face with an open palm, and whatever was gripped after the pose (handlebar, board, rod, tray, phone, paddle) never reached the visible arms.

**Two more grips.** `src/hold.js` gained a pinch (thumb against fingers, worked out from each avatar's own finger lengths for any thickness) and a slot (a cigarette between the first two fingers). With the round grip and the flat hand these cover every held thing. Each thing states its shape once, in `userData.hold` or `holds` in `src/stock.js`; `holdOf` turns that into what a hand closes on, on foot and in the driver's seat alike.

**On foot.** Packets, boxes, chips, burgers, cigarettes and the lighter ride on the captured clips, the way drinks did. Grips made after the pose take an optional shape (`actor.grip(point, side, weight, hold, shape)`) and bring the avatar's arm along. The bike, surfboard, swimming and kayak poses now reach the avatar, which had stood upright through them. The fishing rod moved from the left hip to the middle of the body and up 10 cm, because the right hand could not reach it.

**Car door.** The hand pushes the door from inside, lets go when it swings out of reach, takes it again standing, goes round its back edge and closes it by the outer handle. It used to stay on the inside of a closing door. `edge` in the vehicle's door data is how far back the hand goes round.

**Driver's seat.** The window arm lies along the top of the door. Leaning out, the left hand bears on the door and the right holds the near side of the wheel, with the far shoulder turned in and up to 9 cm of lean for a shorter arm. The wheel grip tilts slightly more across the rim, which keeps the man's wrist under 25 degrees while the car accelerates (28 before).

Checks: `lab/hands.test.mjs` measures 16 more poses per character and runs in four parts (`PART=`). `lab/cabinHands.test.mjs` adds chip, burger, window, cigarette, lighter and leaning out. `lab/getOut.mjs` counts frames with a hand on the door as it opens and closes. One solved hand costs about 0.1 to 0.6 ms on an Apple M2. The surfboard carry, phone, paddle and rail use the same code with their own shapes and were not looked at in place (the phone only on the player). After review the server's hands moved up to the tray, 10 cm above where they had been, the shop handover takes each product's own shape, and the cabin check measures the fingers on the chip and cigarette. Views at the end of [lab/people.md](lab/people.md).

## Review · headroom during entry and exit

The head joint plus 20 cm missed the top of the default man's mesh. Against the curved glass he came through by up to 2.9 cm on the highway, 6 cm on sloping sand and 10.2 cm in Santa Monica. On sand both drivers' hips were about 18 cm ahead of the seat. The transfer used level ground and a fixed district height while the seat moved with the car.

The driver now follows the car body until standing, with a lower seated pelvis and matching leg solve. The expanded `lab/getOut.mjs` measures the skinned crown against the glass and checks the hips in the car body's frame. It reproduced the failures on `7d0aaa5` and passed all 12 sequences after the fix. `node actions.test.mjs` also passed. Only the two default avatars were measured for headroom.

## Driver's seat · 12 cm closer to the wheel, and getting out sitting down

**Seat.** The eye was 64 cm behind the wheel, so the avatars' arms were lengthened (1.19 times for the default woman, 1.10 for the man) and nearly straight, with the body about 25 cm ahead of the backrest. `driverSeat` in `src/cabinSystems.js` is now the one definition of the eye and of the seat's travel; five files had their own copy of the old numbers. The seat (inside and as seen from outside), camera, both cabin bodies, mirrors, glass lighting, held drinks, smoking pose and the start of the door animation follow it. At 12 cm forward the posture in `src/cabinBody.js` could sit up: 1.03 times for the woman, 1.00 for the man, elbows bent, back near the seat. 14 cm was tried and folded the man's wrists to 30 degrees; 10 cm still lengthened the woman's arms. The wheel fills a little more of the view and the road view is unchanged. The passenger's seat did not move. `lab/cabinHands.test.mjs` now allows 1.05 times instead of 1.2.

**Getting out.** Found while checking the seat, and present before it: a ready-made character got out standing, its head 19 to 31 cm through the roof. While a transfer ran, the frame posed the character twice, on foot and then in the door, and the avatar's easing between the two restarted each time, so it stayed at the first. The frame now poses it once, and an avatar unseen for a quarter of a second no longer eases from its old pose. `npm run lab:get-out` (new, in `lab:check`) fails on the old code and passes now.

**A check that failed under load.** `lab/hands.test.mjs` once reported a cup 3.5 to 31 cm from the mouth. The lab page counted its 20 settling frames from page load, so an avatar that arrived later was measured on its first frame; the cup settles on the second. It now counts from the avatar's arrival.

Checks: all 123 commands of `npm test` (the cabin check run as its three parts) pass on an Apple M2. `california.test.mjs` held the old eye position and now reads `driverSeat`. Views were taken in Chrome with ANGLE Metal, stepped by hand: wheel, turn, coffee, water, window, smoking, leaning out, looking down, sideways and back, from outside, and getting out. Not tested on other hardware.

## Review · avatar changes, seated drinks and long frames on hills

Late loads and the outgoing character could replace or clear the active mouth and carry height. Each load now owns its pose data until selected. The walking and cabin copies share `localRig` and release their own bone textures when removed. The final seated weight-shift sample now permits the drink solver. In focused Chromium checks the 17.3 cm gap after switching closed, and the seated woman's coffee sip measured 15° of wrist bend instead of 73°.

At 54 m/s a 75 ms frame crossed the 3 m snap threshold and left the body up to 11.2 cm off the hill on following frames. Springs now follow the vertical movement shared by all tyres, bounded by the grades along and across the car. The extended hill and shoreline checks passed, including reverse travel, slides, a moving origin, partial verge contact and kerbs.

## People · the chosen character drives, and skin holds together far from the origin

The owner reported an unnatural wrist and arm around a held coffee or water, and a first-person cabin that looked off. Causes, with fixes:

1. **Shards.** Rocketbox avatars were skinned from world-space bone matrices, which reach the GPU as 32-bit floats. At mile 314 the car is 310 km from the origin and a float is good to about 3 cm, so the mesh tore, hands worst. `steady()` in `src/cast.js` keeps each copy's matrices relative to its mesh (largest offset 310 904 m before, 1.6 m after). Applied to every worn avatar and to the new cabin body. The generated Custom figure was not affected.
2. **Fingers.** In `src/hold.js` a finger joint took its hinge from its own segment; past a right angle the hinge flipped and later joints opened. All joints of a finger now turn on the first joint's line, and a segment may touch with its middle, so a hand closes on a rim or a bottle neck.
3. **Cabin body.** `src/cabinBody.js` seats the chosen avatar at the wheel in place of the hand-built body in `src/grip.js`, which remains for the Custom figure, while an avatar loads and when it cannot be had. `grip.js` still decides where each hand is and what it holds; the avatar's arms are solved to that with the walking avatar's solver. Chest, shoulders and head are set for driving with the eyes 4 cm ahead of the camera; the head closes to a point from its own eyes. The seat is too far from the wheel for the default woman's arms, so arms are lengthened at the elbow and wrist until the elbow bends, by a fifth at most (1.19 woman, 1.10 man). The solver gained a palm laid flat (`flat`), a grip at the fingertips (`tips`), a preferred side (`face`) and a limit on the elbow's swing (`swing`), which stops a hand on the wheel drifting between two equal poses.
4. The bridged holding pose was replaced in the previous entry.

Decisions: the camera, seat and `src/play.js` were not touched; `california.test.mjs` now counts the avatar as the visible driver. Merged `claude/trusting-feynman-81sk4d` (hill camera, moon, late avatar): callers of `standIn` cover the rig themselves.

Checks: `npm run lab:cabin-hands` (new, in `lab:check`) measures both defaults in the real game at mile 314 and fails on the built arms and on world-space skinning; it steps frames without drawing and takes about 12 s. Passing with it: `lab/hands.test.mjs`, `lab/rocketbox.test.mjs`, `lab/figure.test.mjs`, `lab/cabin.mjs`, `lab/firstLook.mjs`, `lab/hillRide.mjs`, `lab/frames.mjs`, `lab/opening.mjs`, `lab/creator.mjs`, `california.test.mjs`, `lab/districts.mjs`, `check.mjs`, `npm run build`. Before and after views and what still looks wrong are at the end of [lab/people.md](lab/people.md).

## California Incline jitter and the second moon

**Jitter.** On a hill the chase camera took its pitch from the road 3 m ahead minus the car's sprung height. The corner springs damped against world height, so a steady climb held them behind the road and, above roughly 30 m/s on the Incline, against their 11.3 cm stop. Each uneven frame knocked them on or off it and turned the camera by up to 0.037 rad (2.1 degrees): 26 reversals in one recorded descent on an Apple M2. The camera now compares road with road, and the dampers in `src/suspension.js` work against the climb of the road under the car, with the road moving through each sub-step. The same fix removes a smaller bob at town speed and applies to every graded district and highway verge. `npm run lab:hill` drives steady planes at 8, 24 and 54 m/s with uneven frames and keeps the body within 2 mm of them, and checks that a kerb is still absorbed; the old suspension fails it. All 118 commands of `npm test` pass on the result, run in parallel groups. The speed, not the hill alone, was needed to reproduce it, which is why the fixed views never showed it.

**Moon.** The night photograph contains a moon, fixed to the sun's bearing, and the sky shader drew another at its own. `src/panorama.js` now owns one `moonDir`: the photograph turns so its glow sits behind the disc, and the water uses the same direction for its path. The photograph's overexposed core is rolled off so the disc reads.

## People · hands that hold a drink, solved on the avatar's own arm

Cause of the bent wrist: a held coffee or water took the whole avatar off its captured clips and onto the hidden rig's pose, with the cup placed for the rig's proportions. The avatars' shoulders sit 13 to 20 cm higher than the rig's, so the arm ran nearly straight down to a cup at the rig's waist with the hand cocked 57 to 66 degrees sideways to keep it upright, and a raised rim stopped 11 to 27 cm short of the avatar's mouth.

`src/hold.js` closes a hand on a round thing from the wearer's own measured arm, palm and fingers. It searches the side the hand comes from and the elbow's swing for the straightest wrist, shares the hand's turn with the forearm, and closes each finger until it touches. `src/walker.js` records what each hand holds (`holds`) and asks a worn avatar for its mouth and its carry height; `performer` in `src/cast.js` keeps the body on its clips and solves only the holding arm. Measured after: wrist 12 to 17 degrees, palm on the surface, rim on the mouth. `npm run lab:hands` checks this for the default woman and man and fails on the replaced pose (`?hold=off`). See the end of [lab/people.md](lab/people.md).

## First character screen · the generated figure no longer shows through

Three faults drew the old body on the first screen. It stood in until the avatar downloaded; a first choice that arrived after a second one switched the body back on under the newer avatar; and every change of character took the worn avatar off before the next was ready. `dress()` and the avatar bridge also shared one `visible` flag. `covered()` in `src/walker.js` now decides whether the generated body is drawn, using layers, and `dress()` only picks garments. The player's body is hidden from the moment an avatar is chosen, a worn avatar stays until the next is ready, and the stage says "Loading character…" while empty. If an avatar cannot load, the generated figure returns. Passers-by still swap when their avatar is ready. An avatar that arrives after Custom figure was chosen is discarded without hiding it.

`npm run lab:first-look` holds, reorders and fails the downloads in the real creator; it failed on the previous code in three cases and passes now, with `lab/creator.mjs` and `lab/rocketbox.test.mjs`.

## Regression suite · ready-made player and tree cards

Three checks broke when the baked trees and the ready-made player arrived. `src/treeCards.js` called Vite's `import.meta.glob` at import, which plain Node checks of the houses, trees and wharf cannot run; both calls stay literal for Vite behind an `import.meta.env` test, and the build still carries all four Jacaranda files. `california.test.mjs` expected face options on the default character; it now saves a ready-made choice, then the custom figure with a face, then resets to the default. `lab/districts.mjs` found a real dead end: the barber and clothes shops offered a fitting with nothing in it. The fitting now has **Use custom figure**, which opens that shop's own options; Cancel keeps the ready-made character. The district check covers this in both shopping streets.

Merged `main` (Engine Lab) into the branch. On the merged code, all 117 distinct commands of `npm test` pass on an Apple M2 with Node 22, run four at a time rather than as one serial `npm test`. `npm run build` passes. `npm run test:compare` was not run to completion: it needs `npm run build:compare` and Godot first. No frame rate measured.

## Engine Lab · Golden Gate Hotel

Built [a playable split view and sequential renderer test](lab/engines/README.md) in a separate optional export. The shared block uses the existing Bush Street terrace, hotel, parked cars, player Model Y, clothed skinned traveler and sampled gait. The test page supplies one camera and controller to Three.js and Godot Web. Both import the same glTF bytes. Vehicle cornering and tire grip reuse production code. Lobby contact, the finite street and driving speed are test approximations. The production route and save system are unchanged.

The lab exposed differences in material import, texture filtering, focus and animation reset. Enabled vertex paint and mipmap generation in the Godot runtime adapter, kept input in the host page, baked the garment dye and restored the idle skeleton after movement. The build checks for invalid geometry bounds and compressed payloads. No engine migration decision follows from software-only measurements. See [test evidence](records/runs/engines/).

## Repository continuity

GitHub accepted the source and tag. Its separate release upload endpoint rejected the attachments, so the preserved build and ZIP files have their own archive branch. Follow [the recovery instructions](BACKUP.md) to reconstruct and verify the originals. The checkpoint command only sends committed changes to the verified private repository.

## Region pass · tree baker and Santa Monica Jacarandas

`art/trees/bake.mjs` turns Poly Haven's 3.86 M-triangle Jacaranda into a 3,155-triangle tree (simplified wood, 300 leaf cards from seven reused cluster bakes with colour and normal atlases) plus a two-plate stand-in, 807 kB in all, from pinned inputs and reproducible byte for byte. `grove.at` now takes a species id from `src/builder/trees.json`; Santa Monica plants it on 70% of its street trees with two data keys. Form is clearly better from the driving seat; leaves under about 8 m are softer than the plates they replace, draw calls rise 8–14% in five views, and two of those views pay without showing a Jacaranda. No frame rate, no second region rendered, no palm. Checks passing: `lab/treeCards.test.mjs`, `lab/blockLandscape.mjs`, `node check.mjs`, `npm run build`; `lab/districts.mjs` fails as it did before. [Pairs, costs and limits](lab/region.md).

## People · carried cup at the waist, cabin arms follow the character

The bent wrist on a carried cup came from the shared pose, not the bridge: drinks were carried at hip height beside the thigh. The idle carry now sits at the waist in front (`src/walker.js`); seated and raised positions are unchanged. The avatar bridge gained an elbow swing (`relax`, `src/cast.js`) that makes little visible difference on the cup. In the cabin (`src/grip.js`, still the hand-built first-person body) the elbow now swings to suit the hand, the window hand follows its forearm, and sleeves, legs and skin follow the chosen default character through a `cabin` entry on each variant. No cabin before-captures were kept. Not looked at: walking with a cup, turned wheel, lean, roof reach, the default man in the cabin, any real hardware. Checks run are listed in the commit; [images and open points](lab/people.md).

## People · bridged hands hold what the rig holds

Found the bridged-hand fault: fingers had no rest-direction correction, and matching directions alone left the avatar's wrist away from the rig's. Fingers and the knuckle line are now corrected, a two-bone arm correction brings each wrist to the rig's wrist, and clip-to-bridge changes ease over a third of a second. Checks passing: rocketbox test, opening, frames, creator, stride, `node check.mjs`, `npm run build`. Checked on a carried cup in the lab only. [Images and open points](lab/people.md).

## People · apron staff on avatars

Staff with a shop colour and fixed face wear a street avatar with a painted apron in that colour, through a mask baked per avatar from mesh positions (`art/rocketbox.py`, `apron` in the inputs) and one tinted material in `src/cast.js`. Checks passing: rocketbox test, opening, frames, creator, `node check.mjs`, `npm run build`. Lab view only; not yet looked at behind a counter in the game. [Images and open points](lab/people.md).

## City build-out · Bush Street blocks and two Santa Monica crossings

Audited both cities: each already drives and walks end to end on generated streets and buildings from the map extract, so the gap was the detailed street layer near the showpieces. The terraced frontage kit became placeable by data (`streetRuns`, either facing, grade fitted to the relief), and `tools/streetRuns.mjs` generated eleven runs that extend the hotel's street to both sides of Bush from Powell to Taylor. Santa Monica gained signalled crossings at Walgrove × Rose and 23rd × Ocean Park and two traffic routes. Map, elevation and photo hosts were blocked, so nothing new was fetched or compared with references: frontage widths and storeys are from mapped footprints, grades from the 32 m grid, and front type, colours, trees, parked cars and the presence of both signals are invented or assumed.

Passing: `node lab/streetRuns.mjs` (new; in `lab:check`), `node lab/builder.mjs`, `node lab/districtRelief.mjs`, `node lab/bakeLanes.mjs --check`, `node lab/avenues.mjs` (now six junctions), `node lab/cityBuildout.mjs` (new; eight walk probes on Bush Street, assisted drives through both new crossings, a crossing on foot, eleven fixed views), `BUSH=walk,auto node lab/north.mjs`, `APPROACH=1 node lab/north.mjs`, `node lab/opening.mjs`, `npm run lab:check` in full, `node check.mjs`, `npm run build`. Failing before and after this change, in this workspace: `BUSH=street node lab/north.mjs` (sole contact 11.2 and 10.4 mm against a 9 mm limit; tires within 1 mm) and `MORNING=1 node lab/north.mjs` (the drive, breakfast, payment and return complete, then the run stops on a console error from a blocked external host). The new routes and signal shift that deterministic drive's timing: it held at three signals with one local recovery before, and at one signal with none after. Full `npm test` not run.

Cost: presented triangles in six fixed Bush Street views rose 34–79% and draw calls 22–142% under software WebGL; no frame rate measured. Standalone build 81,690,757 → 81,700,950 bytes. Open: real-GPU check, reference comparison, cross streets (the kit needs streets along Z), empty rear lots, no dropped kerb at the mapped drive, verifying the two signals. [Audit, evidence and limits](lab/cityBuildout.md).

## People · two default characters

On the owner's direction the default woman keeps the Female_Adult_03 face on her own body (tank top), with fair skin and the trousers repainted as jeans; a default man was added from Male_Adult_07 with a blue blazer, white shirt and beige trousers and darkened hair. Both are recorded repaint steps in `art/rocketbox.py`; the earlier head-on-another-body join was removed. Female_Adult_08 returned to the street (eight street avatars). Checks passing: `node lab/rocketbox.test.mjs` (10 avatars, 10.06 MB), creator, opening, frames, stride, `node check.mjs`, `npm run build`. The man's shirt is not a polo. [Images](lab/people.md).

## Reference region · scanned finishes on the shared building shell

- **Decision.** Put scanned finishes on the one material every generic building already uses, and choose them through façade family data, instead of texturing buildings one by one. `src/builder/finishes.json` registers plaster, brick, clay tile and plain; `src/builder/facades.json` families name a wall surface, a roof surface and an optional masonry share. The surface rides in the existing per-wall attribute, so draw calls and triangles do not change.
- **Reused.** The shell material, `WallBatch`, the façade recipe, the White Stucco scan already in the game, the benchmark capture, and the hook pattern of the existing lab checks.
- **Source and rights.** Poly Haven Factory Brick, Clay Roof Tiles 02 and the White Stucco relief map, CC0. Pinned by SHA-256 in `art/finishes-inputs.json`, rebuilt by `python3 art/finishes.py`. The per-asset licence statement could not be re-read: polyhaven.com pages were blocked in the workspace and the API has no licence field.
- **Checks.** `node lab/finishes.test.mjs` (added to `npm run lab:benchmarks`), façade, road front, block face, house front, builder, frontage, window study, Monterey and Santa Cruz house, public wharf and plaza garden checks, `node check.mjs` and `npm run build` pass. Matched captures at 17 views show identical draw calls and triangles. The script bundle grows by 806,963 bytes. `npm test` was not run in full.
- **Result and gaps.** Brick and clay tile read clearly at street distance in Santa Monica and Lompoc. Plaster relief is barely visible and Malibu is unchanged. Brick shares and colours are invented. Flat roofs, kerbs and trim on brick buildings are untouched. No CC0 palm exists on Poly Haven or ambientCG; CC0 trees exist only as 1–3.9 million triangle exports and none was adopted. No hardware frame rate. [Pairs and the full reading](lab/region.md).

## People · the player becomes a chosen character

The player now wears a ready-made avatar on the street's clips. Default `p08`: Female_Adult_08's body and clothes with Female_Adult_03's East Asian head and black hair, head skin colour matched to the fair body tone by a recorded converter step. The saved look gained `character`; old saves take the default and keep every other field. The creator opens on a Character row, with the generated figure and all its options under Custom figure. Three avatars added (f03 and f08 reserved for the player, f12 joins the street: seven street avatars). The clip test no longer treats the always-present pack and idle jump state as an action, and wading falls back to the bridge. Checks passing: `node lab/rocketbox.test.mjs` (9 avatars, 8.98 MB; 8 clips), figure, wardrobe, express, frames, creator (updated for the new default), opening, stride, Motion Lab, `node check.mjs`, `npm run build`. Full `npm test` not re-run. Not done: real-hardware play pass, companion, staff. [Images and open points](lab/people.md).

## People · standing idle

Added a procedural standing idle to the shared body: dwell-and-shift weight transfer, pelvis tilt with spine counter, continuous breathing, per-body clocks, and a Stand take in the Motion Lab. Corrected the Motion Lab check's seated ankle height to the measured figure (8.1 cm). Checks: `npm test` passes every step up to `lab/districts.mjs`, which stops on a blocked external image host as before; `node check.mjs`, `node lab/human.mjs`, `node lab/stride.mjs` and `npm run build` pass. Not captured motion; arms remain stiff. No frame rate measured on real hardware. [Note](lab/people.md).

## People and region · rest pose, jacket back, ground probe

Relaxed resting arms; jacket back hangs straight (side hump removed). Merged the fitted CC0 hair, garments and shoes. Inland verge and dry sand gained patch variation. Added a terrain zone probe (`&probe=ground`) after four failed blind shader attempts; it showed the Malibu beach shelf has no shore coordinate or fall, so a tide line needs terrain data. Checks: people, wardrobe, Motion Lab, stride, terrain checks, `node check.mjs` and build pass; full `npm test` last run before the wardrobe merge and stops at `lab/districts.mjs` on a blocked host. Body shapes are in progress in a separate session. [People](lab/people.md), [region](lab/region.md).

## People · ready-made avatar trial

Converted three Microsoft Rocketbox avatars (MIT) and four clips and compared them with the current figures at `?lab=rocketbox`. They are clearly better in body, clothing and motion at about 1 MB and 8.5k triangles each. Not yet used on the street. `node lab/rocketbox.test.mjs` added to `lab:check`; it, `node check.mjs` and the build pass. The body-shapes session was stopped as redundant. [Note](lab/people.md).

## People · passers-by on avatars and clips

Passers-by wear one of six Rocketbox avatars and move on captured walk and idle clips, with the old pose bridged for uncovered actions; `?cast=off` restores the generated figures. A read-only audit found the same hand-rolled pattern in lighting/post, buildings, palms and cars. Checks: rocketbox, figure, wardrobe, express, frames, creator, opening, stride, `node check.mjs` and build pass; full `npm test` not re-run. In-world capture, stride matching, slopes and real-hardware frame rate are open. [Note](lab/people.md).

## Bush Street · baseline import

This is the first Git snapshot of the working game. Earlier exports are preserved separately. The entries below summarize existing project evidence without inventing a prior commit timeline.

- **Bush Street.** Matched the hotel and neighboring street proportions to an exterior reference. Linked raised pavement, lobby floor and contacts. Added a reversible curb parking maneuver. The walk test caught an impassable curb and the arrival test exposed the original lane stop. Both were corrected. [Lab](lab/bushStreet.md) · [Run logs including failed iterations](records/runs/bush).
- **Handling and terrain.** Arcade and simulation handling, suspension testing, city elevation and King City charging. [Driving comparison](lab/handling.md) · [Road dynamics](lab/roadDynamics.md).
- **California journey.** Connected driving, regional attractions, guide material, optional travel starts, piers and city bookends. [Central Coast](lab/central.md) · [Golden Journey](lab/golden.md) · [Pier 39](lab/pier39.md) · [Santa Monica](lab/pierStudy.md).
- **Opening and everyday life.** Dewey Street, character and vehicle setup, breakfast, parking, shops, daily needs, stays and checkpoints. [Opening](lab/opening.md) · [Coffeehouses](lab/coffeehouses.md) · [Motor courts](lab/motorCourts.md).
- **Foundation.** Browser-first rendering and offline distribution with portable content packs, reference comparisons and explicit asset provenance. [Architecture](ARCHITECTURE.md) · [Realism Lab](lab/README.md) · [Sources](DATA.md).

### Preservation checks

A clean source export installed with npm ci, passed the handling suite, built the game and ran the standalone Chromium drive and map without secondary network requests. The retained build includes the Bush Street source note added after the previous preview build. [Restore logs](records/runs/restore).

The import preserves 232 existing run records including temporary test failures, 45 historical export manifests backed by 2,459 verified file hashes, 167 separate review exports and the editable vehicle masters. See the [archive index](records/archive/exports.txt) and [release checksums](records/archive/SHA256SUMS). Generated dependency directories, temporary experiments, private environment settings and retired duplicate builds are excluded.

## People · measured figure

First step of the people upgrade. One CC0 MakeHuman hm08 body now serves the player, pedestrians and staff at its own proportions.

- **Decision.** Keep the earlier rig's joints as pattern space so existing garments, props and motion stay valid, and carry the measured proportions in the bind matrices. A new body shape becomes data from `art/figure.py`.
- **Source and rights.** MakeHuman core assets at a pinned commit, CC0, hashes in `art/figure-inputs.json`. The Mixamo-derived body is no longer the default but is still shipped for `?body=legacy`.
- **Checks.** `node lab/figure.test.mjs` added to `npm run lab:check`. `node lab/frames.mjs`, `node lab/creator.mjs` and the production build pass. `npm test` results and the one environment-dependent failure are in [the run logs](records/runs/people).
- **Gaps.** Faces, eyes and hair are unchanged. Shoes are plainer than before. Trousers and pedestrian shirts are simple shells. The blazer back bulges in side view. No hardware frame rate. `lab/stride.mjs` was already failing and gait metrics were not re-measured. [Before and after pairs and the full list](lab/people.md).

## People · eyes, brows and facial movement

- **Decision.** Use MPFB expression units as per-head morph targets instead of shader bulges and scaled eyeballs. Paint brows and lashes in rest coordinates so they follow the skin.
- **Source and rights.** MPFB expression targets and the MakeHuman iris texture, both CC0, hashed in `art/expression-inputs.json`.
- **Checks.** `node lab/express.test.mjs` added to `npm run lab:check`. Figure, frames, creator, opening and build pass.
- **Gaps.** Waxy skin, no teeth, unchanged hair, fixed catch light, one expression set for all face shapes. [Comparison and limits](lab/people.md).

## Reference region · audit and understory

Audited seven Santa Monica and Malibu views and ranked the weak points. Added a shared low-scrub layer on inland slopes, proven on Malibu, Gaviota and Point Mugu for 1–6% more triangles. Verges, beaches, plant cards and buildings are still open. Teeth, tongue and a skin sheen were added to faces. [Region note](lab/region.md) · [people note](lab/people.md).

## People · fitted hair, garments and shoes

- **Decision.** Take modelled pieces from MakeHuman packs instead of improving the generated shells. Fit each proxy through the figure's own pattern-space solve, merge an outfit into one skinned mesh, and keep outfits as data. Hair reuses the existing head cut path.
- **Source and rights.** MakeHuman system assets, Shirts 01 and Pants 01, CC0. Each file's own header was checked, because several files in the CC0 packs state AGPL3; those, CC BY files and files with no licence line were skipped. Hashes in `art/wardrobe-inputs.json`, table in [DATA.md](DATA.md).
- **Checks.** `node lab/wardrobe.test.mjs` added to `npm run lab:check`. Figure, expression, frames, creator, opening and the production build pass. `npm test` result is in [the run logs](records/runs/people).
- **Gaps.** Crude T-shirt, one body shape for all garments, rigid long hair, no level of detail or hardware frame rate, player hair unchanged, teeth converted but not wired. [Pairs and the full list](lab/people.md).

### Future entries

Add the milestone, implementation decisions, source and rights notes, repeatable checks, remaining gaps and release tag when applicable. Keep original evidence intact. A failing run documents an iteration, and the milestone entry should identify the final result.

### Coastal light comparison · ca4a8c9

The signed Mac package, 15 matched captures, ten-pair comparison, fixed-step film and both wet arrivals are complete. The 27-entry native suite passed before the final sun correction. Both lighting modes were checked again after it. The [run record](docs/native-light.md) retains the rejected shadows and a Metal timeout. Do not promote as a performance release.
