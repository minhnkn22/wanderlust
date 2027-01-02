# Bixby Creek

A place on [Atum World](https://github.com/anka-ventures-labs/atum-world). Needs Godot 4.7.2 and Python 3.

```sh
$GODOT --path game        # W A S D to walk, mouse to look, H for all keys, Escape lets the mouse go
```

You begin beside the car, north of Bixby Creek Bridge in Big Sur. F gets in, and G lets it drive south by itself, over the bridge, across the Little Sur River, past Point Sur, through the redwoods of Big Sur, with ferns and needles below them, past Nepenthe, along the high coast below Partington Ridge past McWay Falls, Esalen and Big Creek, through the rock shed at Rain Rocks, and past Limekiln and Pacific Valley to Plaskett, some 75 km without a stop. Rocky Creek Bridge, the smaller sister of
the same year, lies some 900 m to the north.

For the Santa Monica to San Francisco journey, run `$GODOT --path game res://story.tscn` in a built place or use the [through-drive browser build](#the-through-drive). The default scene above remains the local bridge study.

## Road journal in the story

Press **7** for a photograph of the current view. **Shift 6** opens and closes the viewfinder. Both let you keep moving. Finishing a stop earns a stamped picture. **P** pauses the trip to open your journal. Use the arrow keys or scroll wheel to turn the pages. **P** or **Esc** closes it.

Your trip has room for 32 pictures. The oldest unstamped photo makes way for a new one when it fills. The journal shows the local calendar date and the day and time in the trip. Photos stay on this device. Clearing site data removes them.

## A road of stretches

Highway 1 is cut into stretches of about 4 km, and this is on its way to Malibu, 476 km to the south. Each has a folder in `sources/stretches/` with what it is made from, and one in `game/data/stretches/` with what the game reads.
`game/data/road.json` lists them. The game reads the next one while you drive. [Onward](https://github.com/anka-ventures-labs/atum-world/blob/main/addons/anka_world/onward/README.md) says how.

```sh
sh sources/rebuild.sh onward 3              # the plans of the next stretches, from the newest public photographs and surveys
sh sources/rebuild.sh point_sur             # all of one stretch, a few minutes. The first time with `map` before the others
sh sources/rebuild.sh shared leaves plants  # only to grow the plants again: scanned leaves and bark, then the plants. `shared crowns` measures the redwoods
sh sources/rebuild.sh shared scans          # the scanned surfaces, which are not in Git: a fresh copy needs them before the next line
$GODOT --headless --path game --import
```

The names of those to come stand in `sources/road/onward.json`. So does `more`, which gives a stretch the ground of a landmark that stands off the road, as Point Sur's rock does. `sh sources/rebuild.sh STRETCH STEP ...` does single steps, and `shared` what all have in common. The surveyed heights of a stretch (`map/heights.npz`, 20 MB) are not in Git
except those of Bixby Creek: the step `heights` brings the same ones again. The cars in the turn-outs stand where they stood on an aerial photograph: `sources/stretches/bixby/parked.json` lists them, `people.json` the visitors beside them.

A saved game begins in its own stretch at once, 21 seconds instead of 30 in Big Sur, and the next stretch comes by itself if it is more than 1.2 km off (`SOON` in `game/main.gd`). `tests/onward.gd` drives over the first two lines, `-- far` over the others (`far 0/14` to `far 13/14` share them, one each; when that takes longer than its limit, make it more parts in `tests/checks.json`), and `-- saved` looks at the waterfall and stops far down the road, in the car and far from it.

`tests/seam_pace.gd -- LINE` measures the pace over the end of a stretch, counted from the north. In a stretch's folder `floor.webp` tells what the ground is like under its trees, where the photograph shows crowns: the step `growth` makes it.

The detailed drive covers [seventeen stretches to Gorda](../../docs/coast-south.md). The first three stretches, the house assets, roadside data and swell are in Git. The remaining runtime files and survey downloads have hashes in `store.json`. Use the road store or the matching build archives. A checkout without packs includes the northern three stretches.

Hills beyond the ground of the stretches end 24 km from their middle. `onward` therefore gives a stretch a sheet of its own wherever the last one ends, the step `hills` makes it, and the game finds it in that stretch's folder. The first, around Bixby Creek, is `rebuild.sh shared far`.

```sh
export ATUM_STORE="$HOME/My Drive/Wanderlust/road"                       # wherever the store is. Never write it into store.json
python3 atum/tools/play/store.py get store.json                          # what is missing here, or name one: get store.json molera
python3 atum/tools/play/store.py put store.json big_creek game/data/stretches/big_creek --leave game/data/stretches/big_creek/houses --leave game/data/stretches/big_creek/roadside.json --leave 'game/data/stretches/big_creek/swell.*'     # after a stretch was built, and the same with its map:
python3 atum/tools/play/store.py put store.json big_creek_map sources/stretches/big_creek/map/map.osm
```

`"summers": 2` in `sources/road/onward.json` reads the yellow line out of two summers. Both stretches at a line need the same, or they meet with a kink. `each` still gives Little Sur and Point Sur one, as they were built: after `onward` put their plans back with `git checkout sources/stretches/little_sur sources/stretches/point_sur`, or build them again.

A waterfall is a `falls.json` in the stretch's folder in `sources`, as McWay has it: where it leaves its edge and where it lands. The step `falls` reckons the rest, before `growth`, which keeps plants out of the water. `each.mcway.growing` in `sources/road/onward.json` tells it so, and `beaches` keeps needles and scrub off the sand.

The step `swell` reckons how the swell bends over the surveyed bed, along the whole road at once, since no crest may break off where a stretch ends (`swell.json` and `swell.bin` in each). It takes a quarter of a minute and runs after every new stretch and after every change of `shore`.

After every build lay a ruler down the whole road. It names what is missing, what is steeper than a road can be, and whether the lanes lead from one line to the next:

```sh
PYTHONPATH=atum python3 -m tools.streets.profile game/data/road.json sources/stretches game/data/stretches "ref=CA 1"
```

How houses look is written in `sources/houses.json`, for all stretches: which style goes where, by size, roof or id. The step `houses` measures and dresses them. When a new stretch is built, ask first which outlines lie beside their houses, and put what is right as `shift` into `each` of `sources/road/onward.json`, under `roads` and `changes`, for the step `roads` writes `map/changes.json` anew:

```sh
PYTHONPATH=atum python3 -m tools.houses.scattered sources/stretches/partington/houses.json --shifts
```

Build one stretch after another. Three at once filled the memory of a computer with 8 GB until it restarted.

Every stretch counts metres east (x) and south (z) of its own middle. For Bixby Creek that is 36.37125 N, 121.90275 W. Heights are in NAVD88, in which the sea stands at 0.9 m on average.

| Where | What |
| --- | --- |
| `game/` | The Godot project. `main.gd` puts the place together, `hud.gd` has the keys and what is written, `ears.gd` what is heard. `data/place.json` holds the facts of the place, `data/views.json` the fixed views |
| `game/addons/anka_world/`, `atum/` | The engine, its tools and its rules, pinned by `atum.lock.json` |
| `tests/` | Tests and `checks.json`, the list of them |
| `sources/` | What the place was built from: `road/` the line and style of the road, `stretches/` the map of each with its rules and corrections, heights, measurements |
| `CREDITS.md` | Every source with its licence |
| `STATE.md` | Where the work stands |

Take a newer engine with `git -C ENGINE fetch` and `python3 engine.py update ENGINE SHA`, then run the checks in
[AGENTS.md](AGENTS.md). Make a Mac app with `python3 atum/tools/play/package_mac.py game build/app --version 0.1.0`. It puts `NOTICES.txt` with every
credit beside the app: pass both on together.

## The through drive

The ordinary address begins with a film of the trip, which can be skipped, and then asks who travels: a figure, colours and a name. `?drive=` starts have neither.

G plays the whole trip and not only the car. On foot it walks to the next thing to do, opens doors, orders, sits down, eats, comes back to the car and drives on. At a view it parks, gets out and takes the picture. When the traveller needs a restroom it stops at one and walks to it, along the shoulder where a cliff leaves no room beside the car. Any step or steering gives the controls back, and G again goes on ([pilot.gd](game/story/pilot.gd)).

Plus and minus set the speed that the car holds, up to 155 mph; it still slows for bends, lights and others. The small map shows the way to the next stop, and arrowheads on the ground show the way on foot ([wayside.gd](game/story/wayside.gd)). Every panel can be put away to a tab at the edge. X opens the [screen of the car](web/README.md) with trip, music, films, games and the guide to real places.

Wake on Dewey Street, drive to breakfast, then take the California Incline to the Pacific Coast Highway. Keep driving north. The coast connects to Big Sur, Fort Point and Bush Street. At the fort follow Long Avenue back up to Lincoln Boulevard for the hotel. The reverse route leaves on Pine Street. Press G to let the car drive, steer to take over, C for the next camera, U for a clear view, H for keys and T for the stops. Slow to see the panels again. E uses a nearby charging stop. R can call for a roadside charge.

For the story from bed to window, open the ordinary address. Press Enter through the cards. Walk to the door with W, open it with E, pass the host, leave by the front door and the corridor, get in with F and press G to go to Bubuey's. After stopping, F steps out. At the counter Q pays for the order. Use E at a table, 3 to eat, 4 to sip and E to stand. Return to the car, press F and then G. At Bush Street step out, cross the pavement and use E at the front desk. Follow the hall to the stairs, then walk into the room and up to the window. Enter dismisses the end card and leaves the town open.

For the complete drive from Santa Monica, open `?drive=coast` and press G. This start puts you at the wheel on the California Incline after breakfast at 9:36 in the morning. In the accelerated test the car spent about ten simulated hours in motion and on short breaks. Longer rests can put San Francisco on the following morning. Use T for the stops, C for the view, U for a clear screen and F to get out after stopping.

For shorter drives, add `?drive=mugu`, `?drive=sunset`, `?drive=mist`, `?drive=malibu`, `?drive=carmel`, `?drive=bridge`, `?drive=city` or `?drive=night` to begin at the wheel. Each uses its own save and journal and resumes on a return. Open the plain address to resume the main journey. These links create no photos, receipts or road pay.

For the last few blocks after dark, use `?drive=night` and press G. The car heads down Nob Hill and stops by the Golden Gate Hotel. Get out with F, cross to the hotel and use E at the desk. The final view is upstairs.

For late light on the Big Sur cliffs, let the car finish charging at Pismo Dunes. You have eight seconds after the charge to press G and leave with the full battery. Otherwise the traveller rests in the car for 90 minutes of game time, free of charge, then drives on. Your pace, detours and stops all affect when you reach Bixby. The sunset start is available for a shorter visit.

At Point Mugu you join the highway roughly 340 m before the cut at sunset. Press G and U for a clear view over the hood. Hold the left arrow for a glance out to sea. The drive continues toward Santa Barbara after the rock. Press U again to see the guide. Regional captions follow your position even if you turn back or leave the car. They mark the scenery around you. The next stop can be farther along the road.

Hidden panels stay hidden as you drive from one survey to the next. A brief loading curtain and urgent messages can still appear. A deliberate jump, a failed transfer, a title card or an empty battery brings the guide back.

If the next section fails to load at a map crossing, check the connection, wait a few seconds and drive forward again. If the game says so, press R to try again. The next 80 km of road are fetched ahead of time, so a line that is gone for an hour is not noticed on the way.

The Malibu start faces the gate from about 110 m away. Pull clear of traffic, press F and walk between the posts to the end of the pier. The shops and benches here are scenery. G drives to the next stop and takes breaks along the way. Press G again during a turn-in to pass a stop. Steer or brake to take over.

The coast streams in sections. Expect a brief curtain between the different town and road surveys. The journey passes the named coastal towns. Detailed attraction activities are still missing in several, including the King City side trip. [How the measured and inferred terrain fit together](sources/through/README.md).

### Making a local playtest copy

Use the packed `page` made by the browser build below. For the full drive, restore the private detailed terrain parcels first. Source tools need the project setup described above. The finished copy just needs Node.js 22 or newer and a WebGL 2 browser.

```sh
mkdir -p build/notices
"$GODOT" --headless --path game --script "$PWD/tools/story_notices.gd" -- "$PWD/build/notices"
python3 tools/story_portable.py ~/Wanderlust-native/work/story/page build/California.zip --notices build/notices
```

Keep the archive out of the source tree and off public hosting. The package contains its own loopback server, the static game files and source notices. On a Mac open `Play California.command` in the extracted folder. Alternatively run `node start.mjs` in that folder. The ordinary journey and the drive starts use separate browser saves. A private website and the offline address have different browser storage.

### Playback evidence

To test what a player actually sees over many hours, run `node places/bixby/tools/drive_to_hotel.mjs URL NEW_FOLDER` from the repository root on a machine with Chrome and the project’s Playwright dependency. Supply the address of the running playtest. A fresh browser starts on the California Incline and presses G once. It must park near the hotel entrance. The test only reads the published game state. It cannot jump between sections, move the clock or put the car back on the road.

Use `--story` for the full trip. The browser starts on Dewey Street, walks to the car and presses G. After the car parks at the café the browser gets out, walks to the counter, pays, eats at the table, returns to the car and presses G a second time. In San Francisco it walks from the kerb to the desk and up to the window. The [walking fixture](tools/story_on_foot.mjs) uses the venue plans to choose a route, measures its heading from a short step and steers with W, A, S and D. Every stop is recorded in `visits.jsonl`. The car’s arrival and the end of the story are separate checks. To try the two ends separately, use `--breakfast` for the first morning or `--night --story` for the approach to the hotel and the walk upstairs.

To take up a drive that was cut short, pass `--start` with any direct start from `journey.json`, then `--place STRETCH:X:Z:HOUR:BATTERY` with values from the last row of `drive.jsonl`. `--until STRETCH` ends the run on entering that stretch. For example, `--start malibu --place south_068:1162.222:-781.773:12.867:26.83 --until bixby`. Placing the car is test setup, and parts do not prove one uninterrupted day. Run them one after another, because two browsers on an M2 Air halved the frame rate at Bixby. A full disk costs a picture or a log row and no longer ends the drive. `arrival.json` counts the missed pictures.

Add `--photos` to hide the HUD with U and keep a JPEG at the start, once per kilometre and on arrival. Close to a mapped start or checkpoint the observer also takes a picture after each additional 90 m, so a short bridge or cut can appear in several views. Allow space for about 900 pictures. Add `--night` to exercise only the last 425 m from Nob Hill with picture intervals of 50 m. The drive log records the first frame of each section, charging and parking states, charge, notices and three-second samples of frame intervals, including any delays during picture capture. The arrival report is written independently of the log. A drive that arrives with browser errors still fails the test.

On an installed copy, `"$GODOT" --headless --fixed-fps 60 --path game --script "$PWD/tests/whole_day.gd"` is the long test from bed to window. It walks the visitor through real entrances and up the hotel stairs and uses the car's normal assisted control. It does not advance to an unearned stop, give the player a stamp, place the vehicle on a new leg or change the story clock manually. It is an accelerated simulation with sparse camera updates. Use the browser checks separately for input, streaming and rendering. See [the run](../../records/runs/california-through/door-to-door.txt).

From the repo root, `node places/bixby/tools/story_browser_check.mjs --page /path/to/page --mode coast --dpr 1` tests a fresh start on the Incline, physical travel to the highway, braking, the pier and the city. Pass `--shots /existing/output/folder` for reference pictures. Use `--url` in place of `--page` for an already served site. The coast run checks physical travel past the Point Mugu summit. A second run at `--dpr 2` covers a denser display. The story, coast and detailed road tests all participate in `tools/story_record.sh`.

Use `node places/bixby/tools/coast_reel.mjs http://127.0.0.1:8047/ /path/to/takes` to record short silent driving takes in a clean Chrome context. The test selects a position and hour before each take, engages the same G control as the player and captures the WebGL canvas. An optional `--game-audio` switch includes the game’s own final Web Audio mix. The capture does not use a microphone, system audio, personal browser data or other applications. Each take records its start and end coordinates and odometer. Leave out highlights by passing just the wanted shot names after the output folder.

## The story

The story uses its own save prefix (`user://story-preview-v1`) and keeps the separate highway game's saves intact.

The first morning is one in late May (`start.declination` 20 in `journey.json`): Bubuey's court is 3.5 m wide beside a hall of 6.6 m, and in autumn no sun reaches its floor. Dewey Street's light is baked for the same season (`DECLINATION` in `sources/venues/sm_dewey/block.py`): change both together. The café's dishes have our own names, `sources/venues/sm_bubueys/names.json`.

Before reloading, both browser checks wait up to 30 seconds for the save command and a fresh primary file in IndexedDB. A timeout fails the check and reports whether the command is still queued or the file is late. From this folder, `CHROMIUM=/path/to/chromium node tests/story_save.mjs` exercises a delayed write, an older save, a fresh backup and two timeouts in a disposable browser. It needs Playwright and no game export.

What one hears (`game/story/heard.gd`; `tools/story_browser_check.mjs` listens whether it leaves the page): the car, the air, steps, doors, and what a place's venue file lists under `heard`, muffled by the walls it gives under `rooms`. Recordings are the shared bank `assets/sounds/everyday`. Still without a recording: voices at the café, cutlery, the steam wand, a grinder, a fan (`sources/venues/sm_bubueys/sounds.json`).

```sh
$GODOT --path game res://story.tscn                                              # run the story scene locally
$GODOT --headless --path game --script ../tests/story.gd                         # logic and flow checks
python3 tools/story_web.py --out ~/Wanderlust-native/work/story --template WEB_NOTHREADS_ZIP
node ~/anka-world/tools/play/web/serve.mjs ~/Wanderlust-native/work/story/page --port 8031
```

The owner's own build can have pictured people in it, from packs outside this repository. Without them nothing is missing: [CAST.md](CAST.md).

Story data lives in `game/data/journey.json` and `game/data/venues/`. Each venue shell is its own scene in `game/story/shells/` so visual work can replace a shell without touching `story.gd` or `journey.gd`. See `../../docs/story-slice.md` for anchors, sizes, stand-ins and measurements.
