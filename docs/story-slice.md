# Story Slice 1

## Combined shader recording · 29 December 2026

After the houses, highway, first-visit work, hands and next-stop line came together, four Chrome passes extended the 779 saved programs. Story at 1× and 2× added 72 and 25. Highway 1 at 2× and 1× added 11 and 11. The new version 2 list keeps eight occasions, 898 programs and a first group of 198. There are 1,556 shaders in the shared table.

Both story checks passed 52 assertions each. Both road checks passed 28 each. Each road session entered all 15 stretches, visited the McWay viewpoint and tested the Little Sur to Bixby join and eviction. The recorded high viewpoint above McWay has branches across the foreground. Check the path by the water separately. The last 1× session resumed from the result of the preceding three when the test machine restarted.

These are coverage runs on Linux, Chromium and Mesa with on-demand pictures at a fixed tick. Their frame and memory figures say little about the MacBook. The recorder saw program misses and kept the resulting shaders. Recheck on a fresh profile with normal presentation at both densities before making a performance claim. Recording again after the new coast and venues remains part of the release checks. Use `sh places/bixby/tools/story_record.sh PAGE` for each set of new materials.

## Arriving on a new stretch · 29 December 2026

The previous road benchmark sometimes started outside the measured stretch. The point used to choose the lane is near the centre of the road. On the installed coast, 24 of 56 starts selected the wrong direction or a short side route. The test now traces incoming lanes back from the boundary, rejects driveways, and checks both directions 700 and 1,200 m before each of the fourteen joins. All 56 approaches passed. Results made with the earlier starting points cannot establish a streaming time. The browser probe retains the tested lane chain as it accelerates.

Atum World [#112](https://github.com/anka-ventures-labs/atum-world/pull/112) advances the landscape work according to speed and the approaching join. Growth nearest the next entrance has priority. Its edge and the ground must arrive together. At a change of plan the queues can be abandoned without replacing the current ground. Roads use a 300 m roadside ring until a larger allocation demonstrates a memory saving. The fixed camera and story use the same yellow centre line.

`tools/road_memory.mjs --mode full-road --speed 110 --arrive 20` tracks the request, first visible neighbour and crossing. The counts after the join belong to the new stretch. Compare with 55 mph and with `--bare`. Representative frame timing and GPU memory still need the Mac. A local software-rendered browser can check that a view draws and that a save returns to the same ground.

Slice 1 delivers the playable California story logic in `places/bixby/game` without renaming the folder or modifying Bixby's scene, tests, or saves. No visual dressing was authored; every venue is a plain untextured block shell with collision and named anchors in its own scene file.

## What works

- Wake at 8:06 AM at 2392 Dewey Street with $50.00, standard starting needs, and the `dewey` preview flag earned.
- Three opening title cards with exact old-game wording (`Enter` steps through cards, `Space` skips intro).
- Room walls, furniture blocks, and a shut door block that stops the walker until opened with `E`.
- Walk out over the porch to the white Model Y on the forecourt, board with `F`, and drive 3.7 km of real streets to Berkeley Street by hand, or with `G` for the autopilot.
- Get out with `F`, walk in from the street to Bubuey's counter, and press `E` to pay the default breakfast (`Chagaccino` + `Little Gordo Sandwich` + 15% tip = `$20.13`) once. Repeat presses never charge twice.
- Press `N` to step through all 13 unbuilt legs (`incline` through `san-francisco`), one named stop per press, without crediting simulated mileage, road pay, or production stamps.
- Enter the San Francisco model street, reach Fort Point (`fort-point`, proximity within 45 m or `N`), see the Fort Point line, and get pinned to the Golden Gate Hotel at 775 Bush Street.
- Walk through the open hotel doorway to the desk, press `E` to check in (`bush`), see the end card with `17 / 17` preview stamps, and press `Enter` or `Space` to continue in free roam (`"Nothing ends here"`).
- Separate save prefix (`user://story-preview-v1`) via Atum World `Keep`; existing Bixby saves (`user://game`) stay untouched.
- Data-only reuse: `journey.gd` contains no place names or array-index special cases and is tested against an invented second location (`uji/inn` -> `uji/tea` -> `nara/ryokan`).

## What is real vs what is a model

| Part | Status | Notes |
| --- | --- | --- |
| Journey logic (`game/journey.gd`, `game/data/journey.json`, `game/data/venues/*.json`) | Real | 17 checkpoints (`dewey`..`fort-point` + `bush`), exact old-game quotes, single-charge billing, separate preview vs production stamps |
| Walking, car, saves, keys, clock (`addons/anka_world`) | Real | Reused Atum World `Town`, `Walker`, `Ride`, `Keep`, `Keys`, `Legend`, `LightRig`, `Clock`, `Model Y` |
| Street (`game/data/story/town/`) | Model | Invented 220 m street built by `sources/story/build_fixtures.py` via `tools/streets/build.py`. Labelled `"Model street (not the real place) · Atum World"` in HUD and credit |
| Venue shells (`game/story/shells/*.tscn`) | Model | Plain untextured `BoxMesh` blocks with collision and named `Marker3D` anchors; no materials, lighting, props, or people |
| Legs between Bubuey's and San Francisco | Model cut | 13 labelled one-stop-per-action advances (`N`); zero simulated miles, zero road pay, zero production stamps |
| Screen (`game/story/hud.gd`) | Real | Atum World's panels: hour and needs, next stop, a map of the streets, the roadbook's card, speed. The opening is the older game's three shots (down to the house, round the car, up from the bed), 3.8 s each, under `interface/titles.gd`; Enter goes on, Space leaves |

## Visual replacement contract (for Opus / Fable)

Each venue points to its shell scene via `"shell"` in `places/bixby/game/data/venues/*.json` (and `"extras"` in `journey.json`). `story/shell.gd` mounts the scene at `venue.at` and derives:

- **Walkable floors** from `MeshInstance3D` children of `Floors` (top face AABB -> `town.footing.floors`).
- **Collision solids** from `MeshInstance3D` children of `Solids` (AABB -> `town.footing.blocks`). Any child with `metadata/door = true` is toggled open/closed by `E`.
- **What hangs above a head** from `MeshInstance3D` children of `Overheads` (-> `town.footing.overheads`): the wall over each door, and walls above the height of the solids. It stops the camera and nobody who walks.
- **Named interaction anchors** from `Marker3D` children of `Anchors` (local offset added to `venue.at`).

Replace any `.tscn` file below while keeping those node groups and anchor names; `story.gd` and `journey.gd` need no changes.

| Venue / Extra | Scene file | World origin (`at`) | Footprint (local X × Z, height) | Anchors (local `[x, y, z]` -> world `[x, y, z]`) |
| --- | --- | --- | --- | --- |
| `sm/dewey` (2392 Dewey St) | `game/story/shells/sm_dewey.tscn` | `[10.0, 0.13, 64.0]` | `4.6 × 4.0 m`, `2.7 m` high (doorway `1.0 m` wide at `z = 0.9`) | `spawn`: `[1.8, 0, 0.9]` -> `[11.8, 0.13, 64.9]`; `bed`: `[3.35, 0.56, -0.45]` -> `[13.35, 0.69, 63.55]`; `desk`: `[1.6, 0.74, -1.55]` -> `[11.6, 0.87, 62.45]`; `door`: `[0, 1.0, 0.9]` -> `[10.0, 1.13, 64.9]`; `bay`: `[-6.8, -0.13, 0.9]` -> `[3.2, 0.0, 64.9]` |
| `sm/bubueys` (1814 Berkeley St) | `game/story/places/sm_bubueys.tscn`, the real place | `[0, 0, 0]` of `data/story/sm_berkeley` | The café, its court and yard, from [the survey](../places/bixby/sources/venues/sm_bubueys/README.md) | See there |
| `sf/golden-gate` (775 Bush St) | `game/story/shells/sf_golden_gate.tscn` | `[10.0, 0.13, 40.0]` | `5.6 × 6.0 m`, `3.2 m` high (`1.6 m` open entry at `z = 0.0`) | `door`: `[0, 1.0, 0]` -> `[10.0, 1.13, 40.0]`; `desk`: `[2.7, 1.04, 0]` -> `[12.7, 1.17, 40.0]`; `seat`: `[2.2, 0.48, 2.2]` -> `[12.2, 0.61, 42.2]`; `bed`: `[4.3, 0.56, -2.0]` -> `[14.3, 0.69, 38.0]`; `bay`: `[-6.8, -0.13, 0]` -> `[3.2, 0.0, 40.0]` |
| `sf/fort-point` (overlook + bridge blocks) | `game/story/shells/sf_fort_point.tscn` | `[0.0, 0.0, -82.0]` | Rail `12 × 0.25 m` at `z = -10`; bridge block span `180 m` at `z = -90` | `viewpoint`: `[0, 0, 0]` -> `[0.0, 0.0, -82.0]`; `bay`: `[3.2, 0, 6.0]` -> `[3.2, 0.0, -76.0]` |

Street geometry: main road runs along `x = 0` from `z = -112` to `+112` (`9.0 m` wide, kerb `0.13 m`, east pavement `x = +4.5..+6.3`, east lot line `x = +10.0`). Rebuilt by `places/bixby/sources/story/build_fixtures.py`.

## A scene has streets of its own

A venue stands `at` a place and may be turned by `yaw`, radians about Y, since houses seldom stand on the compass.

In `data/journey.json` a scene may name its `town` (a folder of `tools/streets`), `shadows` for a real place under the sun, and where one arrives (`entry_car`, the middle of the car, and `entry_yaw`, -Z forward).
A venue's `outside` is a script for the street and houses round it, with ground of its own in a hole of the town, and `reach` how near one must be for both to be drawn (`story/shell.gd` has what it must answer).
Berkeley Street lies in `data/story/sm`, [the real streets as far as Dewey Street](../places/bixby/sources/streets/sm/README.md). `skip_floors` of a venue leaves out a floor that it has only for being looked at alone.
`story.gd` opens that town behind the curtain, hands the car over with `Ride.carry_over`, gives the walker its new ground and the map its new streets, and lets the old town go. A place says itself where its door, counter,
seat, desk and bay are: its anchors go into the venue when it is mounted, so the journey's pin cannot disagree with it. A stop on other streets is reached with `N` and still has to be visited: only the road to it is left out.

`tests/story.gd` walks from the bay through the gap in the picket fence and the open door to the counter, on the place's own solids. That and Chrome found a bay that stood 1.1 m in the fence, out of which nobody could get.

## Big Sur Highway 1 in a browser tab (Slice 4a)

When the story reaches `julia-pfeiffer` (or via `storyDebug.jumpScene('big_sur')`), `story.gd` opens the real three-stretch Highway 1 road (`point_sur` → `little_sur` → `bixby`, northbound) using Atum World's `onward/road.gd`, `onward/stretch.gd`, and `main.gd`'s `place.json` look setup (ground, sea, finishes, bridges, houses — without plants or hills). The player keeps the same Model Y, needs, money, HUD, and save prefix (`user://story-preview-v1`, now also recording `stretch`), and drives seamlessly across both stretch borders (`G` autopilot drives north to Bixby Creek Bridge).

Engine support (`atum-world` `feat/road-in-a-tab`, `6e188377`, rebased on `main` `2f56795b`):
- `onward/stretch.gd`: `Stretch.Reader` splits stretch reading into small per-frame steps without `WorkerThreadPool` and releases references in `_exit_tree()`.
- `onward/road.gd` & `onward/later.gd`: `incremental` mode (default on web) plus `manifest.json` + `later` remote staging into a disposable temp directory outside `user://` (no PCK per stretch), with `bring()`, late-reply dropping, `cancel()`, and `Later.clear_dir()` truncation/deletion on `_leave()` and `_exit_tree()`. Native threaded behavior is unchanged.
- `streets/town.gd` & `landscape/land.gd`: on-demand `.glb.bin` section streaming via `later` (1 section parsed/frame, cancelled when far) and inline terrain piece building (`batch_size = 2` on web, `8` native).
- `environment/scanned.gd`, `landscape/ground.gd`, `display/panel.gd`: raw file texture fallback, null-texture guard for headless checkouts without imported scans, and skipping `SCREEN_SPACE_AA_SMAA` in `gl_compatibility`.

Story streaming & `shell.gd near()` spread:
- Moved Bubuey's crowd (`assets/people/lookout.pck`, 6.0 MB Br), Bubuey's plants (`assets/story/sm_bubueys/plants.pck`, 1.1 MB Br), 365 Santa Monica town sections beyond 180 m of Dewey Street (8.5 MB Br), the 15 S3TC-packed Big Sur Poly Haven scans (`assets/road_scans.pck`, 71.6 MB Br; 720 -> 90 MB VRAM), and all 3 Big Sur stretches (`parts/data/stretches/{point_sur,little_sur,bixby}`) to `parts/`. Initial download dropped from 70.4 MB to **53.6 MB** Brotli (under the 100 MB ceiling).
- `story/shell.gd` `near(eye, gently := false)` now spreads `root` mounting, `outside` mounting, and post-eviction `root` re-instantiation across separate frames in browser play, at most one venue step per frame (without editing `sm_dewey*.gd` or `sm_bubueys.gd`).

### Raw stretch texture cost (before any ground texture compression)

| Stretch | `ground.webp` (file -> uncompressed RGBA8+mips VRAM) | `floor.webp` (file -> uncompressed RGBA8+mips VRAM) | `town/` sections | Total stretch in `parts/` (Brotli) |
| --- | --- | --- | --- | --- |
| `point_sur` | 6272 × 5888 (13.60 MB -> ~187.8 MB VRAM) | 3137 × 2945 (0.54 MB -> ~47.0 MB VRAM) | 925 files (17.96 MB) | 48.28 MB |
| `little_sur` | 4224 × 5376 (8.56 MB -> ~115.5 MB VRAM) | 2113 × 2689 (0.39 MB -> ~28.9 MB VRAM) | 559 files (13.21 MB) | 33.22 MB |
| `bixby` | 3584 × 4992 (7.56 MB -> ~91.0 MB VRAM) | 1793 × 2497 (0.44 MB -> ~22.8 MB VRAM) | 452 files (11.28 MB) | 29.37 MB |

### Browser measurements across stretches 1, 2, and 3 (`story_browser_check.mjs --mode road`)

Measured 27 December 2026 on M2 Mac mini (8 GB), headless Chrome (`1280 × 720`, 2× Retina `dpr=2`, Metal ANGLE, cold profile, `story_programs.json.xz` = 372 programs / 94 KB, **0 errors**, `ahead: taken 242 / waited 0 / hurried 0 / missed 0`). Memory is macOS `footprint -p` (`phys_footprint`) for Chrome's `--type=renderer` (Tab) and `--type=gpu-process` (GPU), with `ps` RSS in parentheses. Initial download: **53.63 MB** (`readyMs`: **3.78 s**; full `--mode story` 2×: **3.61 s**, 22/22 checks, 0 errors).

| Stage (2× Retina, `dpr=2`) | Active stretches | Frame time (median / p95 / worst) | Tab `footprint` (RSS) | GPU `footprint` (RSS) | Combined `footprint` | Cumulative transfer |
| --- | --- | --- | --- | --- | --- | --- |
| Stretch 1 (`point_sur`) | `point_sur` | 16.7 / 16.8 / 33.3 ms (0 > 100 ms) | 1,199 MB (240 MB) | 1,568 MB (156 MB) | **2,767 MB** | 163.3 MB |
| Stretch 2 (`point_sur -> little_sur` cross) | `point_sur`, `little_sur` | 16.7 / 33.3 / 99.9 ms (0 > 100 ms) | 1,244 MB (222 MB) | 1,864 MB (152 MB) | **3,108 MB** | 189.9 MB |
| Stretch 3 (`little_sur -> bixby` cross, `point_sur` evicted) | `little_sur`, `bixby` | 16.7 / 33.4 / 100.1 ms (1 > 100 ms) | 1,341 MB (226 MB) | 1,637 MB (165 MB) | **2,978 MB** | 216.0 MB |
| Stretch 3 evicted (`bixby` alone, north of Bixby Bridge) | `bixby` | 16.7 / 16.7 / 66.6 ms (0 > 100 ms) | 1,353 MB (226 MB) | 1,364 MB (154 MB) | **2,717 MB** | 220.5 MB |

At 1× (`dpr=1`, before Big Sur shaders were merged): Stretch 1 = 1,195 / 1,407 MB (2,602 MB), Stretch 2 = 1,290 / 1,703 MB (2,993 MB), Stretch 3 crossing = 1,301 / 1,478 MB (2,779 MB), Stretch 3 evicted = 1,318 / 1,212 MB (2,530 MB), crossing worst frame 66.7 ms.

### The whole, measured · 28 December 2026

Chrome on the mini at 1x, with the shaders recorded anew (390 programs, 96 KB), all 26 checks of the story and 9 of the road:

| | |
| --- | --- |
| Before one can move | 65 MB, 3.9 s |
| From the bed to the car | 16.7 ms in the middle, longest 67 ms |
| The first 158 m, driven by itself | 16.7 ms, longest 117 ms (2,333 with the old list of shaders) |
| Highway 1, crossing into the second and third stretch | 16.7 ms, longest 183 and 200 ms |
| Memory (`footprint`), end of the story | tab 1,483 MB, graphics 1,075 |
| Memory while two stretches of road are there | tab 1,442 MB, graphics 1,965 |

Memory is far over what it should be. Nothing here is measured on a MacBook yet, and only the first 158 m of the 3.7 km to breakfast are driven by this check.

A stretch that was asked for and then jumped over is let go by the engine (`onward/road.gd`, `streets/town.gd`, #96); before, it could keep the same stretch from ever loading again.

### Recording the shaders anew

`sh places/bixby/tools/story_record.sh PAGE` plays the story and Highway 1 through on an ordinary and a sharp screen and writes `story_programs.json.xz` from nothing. Do it whenever a shader, a kind of surface or a place has changed. The check says so: with the houses of Santa Monica but the old list, `missed` was 91 and the picture stopped for 2.3 seconds 40 metres after the car set off. The list of 28 December with Bush Street, the hotel and the lighter Highway 1 has 423 programs.

The parked cars of Bush Street are the whole light copies all along the street: the copies with a tenth of the triangles had no glass or wheels, and one arrives beside them. `streets/lot_cars.gd` takes their place with the street's second pass.

## Measurements

With shaders made ahead (`places/bixby/tools/story_programs.json.xz`, 318 programs across 1× and 2× densities, 71 KB compressed), `display/ahead.gd` occasions (`early`, `drive`, `bubueys`, `sf`), pre-built lighter meshes for Model Y (`dressing/lighter_files.gd`), initial web town fill limited to 160 m, and first-look warmup (from the wheel with its three mirrors, inside the room, and out of the door) behind the opening curtain — measured 27 December 2026 on the M2 Mac mini (8 GB) in headless Chrome (`1280 × 720`, local Brotli server, cold profile):

| Run (`story_browser_check.mjs --mode story`) | Download | Time to card 1 | Room & forecourt (worst) | First 32 s drive (worst per 8 s) | Ahead (`taken / waited / hurried / missed`) | Page / GPU RSS |
| --- | --- | --- | --- | --- | --- | --- |
| Before (empty `programs.json`, 1×) | 68.6 MB | 6.57 s (14.5 s cold) | 5,717 ms (boot+first look) / 183 ms | 450 / 17 / 133 / 17 ms | 0 / 0 / 0 / 0 | 227 / 101 MB |
| Before (empty `programs.json`, 2×) | 70.4 MB | 10.93 s | 1,200 ms | 3,583 / 267 / 1,900 / 33 ms | 0 / 0 / 0 / 0 | 247 / 110 MB |
| **After (`story_programs.json.xz`, 1×)** | **70.4 MB** | **4.47 s** | **33 ms** (0 > 100 ms of 575) | **117 / 17 / 17 / 17 ms** | **248 / 0 / 0 / 0** | **290 / 135 MB** |
| **After (`story_programs.json.xz`, 2×)** | **70.4 MB** | **4.37 s** | **50 ms** (0 > 100 ms of 582) | **150 / 33 / 33 / 17 ms** | **300 / 0 / 0 / 1** | **250 / 124 MB** |

Steady driving and post-story frames stay at 16.7 ms median / 16.7–16.8 ms p95 (`tests/story.gd`: 92/92 checks green). Note: at 2× in `gl_compatibility`, `Panel.fit()` logs one benign `Screen-space AA` warning; no visual change.

The table below is of the earlier plain model before the real room and streets.

Measured on 27 December 2026 on an M2 Mac mini (8 GB) in headless Chrome (`1280 × 720`, Metal ANGLE, local Brotli server on `127.0.0.1:8031`) via `places/bixby/tools/story_browser_check.mjs`. Memory was sampled via `ps -axo pid=,rss=,command=` filtered to the isolated Chrome profile (`--type=renderer` for page, `--type=gpu-process` for graphics). Frame times were measured over 3 seconds of steady `requestAnimationFrame` deltas after gameplay.

| Build | Export (unpacked -> Brotli) | Bytes before move | Time to ready | Page RSS (JS heap) | GPU process RSS | Frame time (median / p95 / max) | Errors |
| --- | --- | --- | --- | --- | --- | --- | --- |
| First proof (room + street, no car) | 42 MB -> 9 MB | 9.27 MB (9,272,779 B) | 1.40 s | 324 MB (27 MB) | 95 MB | 16.7 / 16.7 / 16.8 ms (181 frames) | 0 |
| Full Slice 1 (room + street + Model Y) | 59 MB -> 18 MB | 17.68 MB (17,681,173 B) | 5.54 s | 193 MB (45 MB) | 65 MB | 16.7 / 16.7 / 16.8 ms (181 frames) | 0 |

Scratch output footprint: `~/Wanderlust-native/work/story` uses 94 MB total (`73 MB` in `page/`, `21 MB` in `game/`).

## Tests run

- `places/bixby/tests/story.gd`: **PASS** (`STORY OK, 77 checks`) — second-location data-only fixture, 8:06 start, 3 opening cards, door collision/open, manual driving, single breakfast charge, duplicate charge blocked, 13 unbuilt cuts with 0 simulated miles / 0 road pay / 0 production stamps, Fort Point proximity, 775 Bush Street check-in, 17 preview flags, end card, free roam, save/reload continuity, and existing Bixby `user://game.auto` untouched.
- `places/bixby/tests/start.gd`: **PASS** (`START OK, on foot and at the wheel`) — Bixby scene still runs (non-Git Poly Haven scan warnings appear in a fresh worktree without `rebuild.sh shared scans`).
- `places/bixby/tools/story_browser_check.mjs --mode room`: **PASS** (0 errors, 1.46 m walked in Chrome).
- `places/bixby/tools/story_browser_check.mjs --mode story`: **PASS** (18/18 checks, 0 errors, bed -> cards -> door -> car -> manual drive 175.6 m -> Bubuey's single charge -> 14 cuts -> SF -> Fort Point -> 775 Bush St check-in -> 17/17 end card -> free roam).

## How to build and open the page

```sh
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT
export ATUM="$HOME/anka-world"
~/Wanderlust-native/tools/py/bin/python3 places/bixby/tools/story_web.py \
  --out ~/Wanderlust-native/work/story \
  --template ~/Wanderlust-native/work/web/tpl/web_nothreads_release.zip
node ~/anka-world/tools/play/web/serve.mjs ~/Wanderlust-native/work/story/page --port 8031
# Open http://127.0.0.1:8031/
```

## Engine

Pinned at Atum World's feat/titles, on main's #92. It brought `interface/titles.gd` and keys that a browser need not name. The proposed change to `threads.gd` was not taken: without threads Godot runs such a task at once, in place.

With the real café (27 December 2026, the same machine, others at work on it): 84 MB unpacked, 35 as they travel, ready in 3.1 to 3.7 s, Berkeley Street open 0.7 s after `N` and drawn about 2 s after it, page 359 to 481 MB,
graphics process 169 to 212 MB, 16.7 ms a frame in the hotel. While the machine was short of memory the same step once took 14 s.

## Two stop-gaps and a rule · 28 December 2026

- In a browser nothing is saved on the road (`story.gd`, `_save_now`), since a page cannot begin there until its stretches have come. A page that is loaded again begins before the road.
- `_step_warm` sets the camera's layers back when it ends. Without that the car's cabin and Bubuey's room were not drawn, and every check was green: `insides` in `storyState` says it now.
- **Look at the pictures of each run** (`--shots`), whatever the checks say.

## Highway handoff and recovery · 28 December 2026

A cut pauses play and leaves the current stop intact until the next stretch opens. If the download fails, N retries. At a late crossing the player stops on the last visible ground. N for Bixby loads the bridge's own stretch before placing the car. The labelled Point Lobos and Santa Cruz cuts stay there until the move to San Francisco.

## Browser memory pass (`feat/road-light`, Atum World `72222feb`) · 28 December 2026

Measured strictly by macOS `footprint -p` (`phys_footprint`) at `1280 × 720`, 2× Retina (`dpr=2`), headless Chrome (Metal ANGLE, M2 Mac mini 8 GB) via `places/bixby/tools/road_memory.mjs`:

### Where memory goes & Three.js reference (`1280 × 720`, `dpr=2`, `footprint -p`)

| Build & Stage (`dpr=2`) | Tab `footprint` | GPU `footprint` | Combined `footprint` | WASM (alloc / used) | JS heap | `glTex` / `glBuf` / `glRB` | Programs | Worst frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Old Three.js (`src/`)**: Dewey start | 1,416 MB | 1,081 MB | **2,497 MB** | — | 708 / 757 MB | ~375 / 61 / — MB | 61 | 4,200 ms |
| **Old Three.js (`src/`)**: 30 s drive (Ocean Ave) | 2,371 MB | 1,545 MB | **3,916 MB** | — | 1,295 / 1,431 MB | ~636 / 143 / — MB | 100 | 266.6 ms |
| **Old Three.js (`src/`)**: 60 s drive (CA Incline) | 2,440 MB | 1,706 MB | **4,146 MB** | — | 1,567 / 1,712 MB | ~659 / 171 / — MB | 100 | 666.6 ms |
| **Godot baseline (`e9905176`)**: Dewey start | 587 MB | 839 MB | **1,426 MB** | 138 / 122 MB | 122 / 152 MB | 177 / 69 / 42 MB | 401 | — |
| **Godot baseline**: Stretch 1 (`point_sur`) | 1,171 MB | 1,589 MB | **2,760 MB** | 427 / 414 MB | 218 MB | 468 / 279 / 42 MB | 534 | 2,483 ms |
| **Godot baseline**: Stretch 2 overlap (`point_sur+little_sur`) | 1,354 MB | 1,890 MB | **3,244 MB** | 513 / 429 MB | 242 MB | 615 / 389 / 42 MB | 534 | 200 ms |
| **Godot baseline**: Stretch 3 evicted (`bixby`) | 1,380 MB | 1,376 MB | **2,756 MB** | 513 / 428 MB | 237 MB | 347 / 190 / 42 MB | 534 | 516.6 ms |
| **Round 1 S3TC (`34d23f17`, pre-`feat/dewey`)**: Dewey start | 570 MB | 854 MB | **1,424 MB** | 138 / 121 MB | 121 / 150 MB | 177 / 69 / 42 MB | 401 | — |
| **Round 1 S3TC**: Stretch 1 (`point_sur`) | 904 MB | 1,153 MB | **2,057 MB** | 351 / 307 MB | 126 MB | 236 / 279 / 42 MB | 401 | **50.0 ms** |
| **Round 1 S3TC**: Stretch 2 overlap | 947 MB | 1,318 MB | **2,265 MB** | 351 / 307 MB | 126 MB | 280 / 389 / 42 MB | 401 | **83.3 ms** |
| **Round 1 S3TC**: Stretch 3 evicted (`bixby`) | 948 MB | 1,025 MB | **1,973 MB** | 351 / 307 MB | 126 MB | 190 / 190 / 42 MB | 401 | **83.4 ms** |
| **Round 2 full (`bc9e40c5`, w/ `feat/dewey` + layered ground, stale `programs.json`)**: Dewey start | 643 MB | 1,021 MB | **1,664 MB** | 199 / 138 MB | 97 / 126 MB | 184 / 74 / 42 MB | 428 | — |
| **Round 2 full**: Santa Monica 30 s drive | 591 MB | 1,073 MB | **1,664 MB** | 199 / 137 MB | 98 / 102 MB | 189 / 74 / 42 MB | 485 | 966.6 ms (stale shaders) |
| **Round 2 full**: Bubuey's (Dewey unloaded) | 731 MB | 1,112 MB | **1,843 MB** | 199 / 135 MB | 141 / 156 MB | 189 / 68 / 42 MB | 592 | 2,149.8 ms (stale shaders) |
| **Round 2 full**: Stretch 1 (`point_sur`) | 1,095 MB | 1,412 MB | **2,507 MB** | 344 / 295 MB | 257 / 272 MB | 303 / **222** / 42 MB | 594 | **99.9 ms** |
| **Round 2 full**: Stretch 2 overlap | 977 MB | 1,554 MB | **2,531 MB** | 344 / 309 MB | 106 / 134 MB | 352 / **303** / 42 MB | 594 | **100.0 ms** |
| **Round 2 full**: Stretch 3 evicted (`bixby`) | 1,055 MB | 1,301 MB | **2,356 MB** | 344 / 310 MB | 172 / 192 MB | 261 / **154** / 42 MB | 594 | 483.4 ms |

Note: Round 2 numbers above were taken **before** fixing two additional items now committed on `feat/road-light` (`72222feb`): (1) `Standing` & `Seated` weakref caches freeing ~56 MB of Bubuey's person VRAM textures on unmount (`51 MB RGBA8` + `4.6 MB RGB8` + `4 MB RGBA16F` + `2 MB glBuf` seen in `prof-r2`), and (2) re-recording `story_programs.json.xz` (which cuts `programs` from `428–594` back down to `~220–260` and removes the stale-shader spikes).

### Changes implemented (`feat/road-light`, Atum World `72222feb` based on `main` `3ae16184`)

- **GPU-packed full-res ground & floor (S3TC DXT5 ATEX, `--raw` over HTTP `.br`)**: `pictures.gd` / `pictures_pack.gd` / `landscape/ground.gd` (`Ground.picture()` keeps `main`'s `_pile` layered scans). VRAM for all 3 stretches' `ground.webp` + `floor.webp` dropped from **493 MB → 123 MB**. Wire sizes (`.br`): `point_sur` 30 + 2.4 MB, `little_sur` 19 + 1.6 MB, `bixby` 16 + 1.7 MB. `--raw` stores uncompressed DXT5 blocks inside ATEX so HTTP `.br` handles wire compression without holding zstd + raw simultaneously in WASM. All three browsers on Apple Silicon (Chrome, WebKit/Safari, Firefox) report both `WEBGL_compressed_texture_s3tc` and `EXT_texture_compression_bptc` supported; WebP fallback stays intact.
- **Individual streamed road scans (`data/road_scans.json`)**: replaces the 71 MB `road_scans.pck` MEMFS parcel with 37 individual ATEX channels streamed via `later.ask()` directly into `Scanned.put_bytes()`, omitting unused `arm` maps on ground/house scans, streaming the 5 ground scans (`grass_ground`, `dry_ground_rocks`, `rock_face_03`, `aerial_rocks_02`, `forest_leaves_04`) and 4 house scans with `keep_raw`, and calling `release_raw()` once stretch 1 builds its ground/fronts; `_unmount_road()` releases `_road_scans`.
- **Direct `ArrayMesh` terrain & skipped LODs in `gl_compatibility`**: `landscape/land.gd` uses `piece_size = 128` (`batch_size = 1`) on web and builds `ArrayMesh` directly without `ImporterMesh` shadow copies or dead `generate_lods()` buffers in `gl_compatibility` (cutting `glBuf` by **-57 MB** on `point_sur`, **-86 MB** on overlap, **-35 MB** on `bixby`), plus clears arrays on `close()`; `heights.gd` clears temporary compressed/decode buffers immediately; `dressing/bodywork.gd` skips `Lighter` LODs in `gl_compatibility` (removing 5.8 MB `.lighter.bin` from `index.pck`).
- **Venue unloading & deferred Bubuey's parcels**: `story/shell.gd` drops `_packed` and `root` completely when `away > reach * 1.2` instead of re-instantiating off-tree; `people/standing.gd` & `people/seated.gd` cache via `weakref` so ~56 MB of café guest/crowd VRAM releases when leaving Bubuey's; `story_web.py` moves Bubuey's `scans.pck` (stripped of `.import`) and `room_light.pck` (`room.glb`, `yard.glb`, `room_light/`) into `parts/` (keeping initial download at **53 MB** even after `feat/dewey`'s 1,028 houses).
- **Incremental `Dash` ribbon laying (Bug c)**: `streets/dash.gd` spreads street ribbon building over frames (`step_budget_ms = 4.0` on web, synchronous native), dropping `DASH` frame cost from **155–170 ms → 7.8–12.3 ms** at boot and every stretch crossing.
- **Async Highway 1 reload restore & offline resilience (Bugs a, b, d)**: `_restore_road_async()` stages scans + stretch behind the initial curtain on web reload (re-enabling road saves in `_can_save()`); `_travel()` uses `_stage_road_candidate()` / `_commit_road_candidate()` so offline failures keep the previous scene playable with a plain notice and retry; `story_browser_check.mjs` verifies reload, offline+retry, `__heard` road audio + `ears.settle()`, `insides`, and fails on shader errors (`MAX_TEXTURE_IMAGE_UNITS` / compilation / linking).
- **Still open / blocked by shared `heavy.sh` lock**: re-recording `places/bixby/tools/story_programs.json.xz` (`story_record.sh`), final `--mode story --shots` / `--mode road --shots` runs, and raw-WebP `before_*.png` ground stills (blocked at wrap-up by another agent's PID `24553`/`27721` `bush/all.sh` holding `/tmp/wanderlust-heavy.lock` for 40+ min). Re-run `story_web.py`, `story_record.sh`, and `story_browser_check.mjs --shots` once the lock clears. Target of ≤ 1.2 GB (`dpr=2`) is not yet reached (~1.66 GB SM / ~2.0–2.3 GB road before fresh `programs.json` and `Standing`/`Seated` weakref savings); the remaining largest consumers are WebGL2 shader programs (~350–500 MB across Tab+GPU when stale), `Land` full-density 2 m vertex/index buffers (`154–303 MB` `glBuf`), `index.pck` in MEMFS (73 MB), WASM linear memory peak (`344 MB` on road, `199 MB` in SM), and `sm_dewey`'s uncompressed `RGBA8`/`RGB8` room textures (~103 MB while inside Dewey).

Both immediate and periodic saves skip streamed stretches. An older save on an unavailable stretch keeps its wallet and stamps and starts at the guest room with the car outside. Native trips can still resume on a local stretch.

The headless story test covers a missing stretch, retry, old saves, the periodic save and the Bixby cut. The full web export checks for the car, required parcels, scans and street sections before staging. Browser checks require visible neighbours and actual arrival on the highway. A failed recording round stops before replacing the repository's shader list. Use the engine's road and town cancellation fixes when updating the pin.

## The real hotel at the end · 28 December 2026

Fort Point stays on the model street (scene `sf`). `N` from there leads to the scene `sf_bush`: Bush Street out of the city's survey, with the Golden Gate Hotel at 775 (Fable's `story/places/sf_golden_gate`). One arrives 70 metres up the street, on a lane that runs down past the door, and the stamp comes only at the desk.

A scene may name `parcels`, folders that a page leaves out of its first download and fetches when somebody goes there, and a `latitude` of its own for the sun. `story_web.py` packs them, without Godot's `.import` files. If they do not come within a minute the story stays where it is and `N` tries again. A page that is loaded again there fetches them behind the first curtain and goes on where one stood, as on Highway 1.

A fetch behind the curtain gives up when nothing at all has come for eight seconds and something failed (`Later.silent()`), and after a minute on a slow line. If that initial fetch fails, the opening town stays paused with the retry notice. Autosave and close leave the original trip alone. `N` retries the saved position, including after check-in when there is no next stop. During the fetch the story ignores further actions. Ordinary travel still leaves the departure scene playable on failure.

The café opens as soon as its visual parcels arrive. Its optional recordings start through `Heard` when available. Leaving cancels outstanding café requests. The hotel builds its surroundings with one-shot frame callbacks that disconnect when the hotel is freed. Check-in uses distance in three dimensions so it cannot be triggered from the guest room.

## The café is heard at work · 28 December 2026

Bubuey's has its voices, table silver, plates, steam wand and grinder from the engine's set `assets/sounds/cafe`, seven sounds from nine CC0 recordings. A row under `heard` in a venue's file may name such a set (`"bank": "cafe"`); a page fetches it with the café's other parcels, and `heard.gd` begins with it when it is there. Levels are what such things usually measure in dB(A) at 1 m; the mix has not been judged by ear. A slow ceiling fan is left out: no free recording of one was found, and it can hardly be heard.

## The trip is alive (`feat/one-trip`, Atum World `4d9cd7d1`) · 28 December 2026

- Pinned Atum World `4d9cd7d1` (`feat/one-trip`), adding the reusable data-driven `addons/anka_world/journey/trip.gd` module (Basics layer, zero dependencies).
- Wired `Trip` into `places/bixby/game/journey.gd`, `story.gd`, and `data/journey.json` using the old Three.js game's exact rates, prices, road pay (`$6.00` per 10 miles), Bubuey's breakfast/coffee restoration (`+72` food, `+18` water, `-13` comfort, capped `+18` caffeine energy), hotel sleep + morning breakfast at 775 Bush Street, edge-triggered low-need notices, and free roadside battery rescue (`+8%` charge, `+0.5 h`) so an empty battery never strands or speed-limits the player.
- `N` (skip ahead) now runs the same `Trip` driving simulation once per leg (`applied_legs` persisted in saves) only after the destination loads, so failed downloads and reloads never apply distance, pay, or stamps twice. Verified by headless `tests/trip.gd` (21 checks) and `tests/story.gd` (123 checks).
- Service stops along the 15 Highway 1 stretches (`places/bixby/game/data/services.json`, reproducible via `places/bixby/sources/services.py`): 31 stops across 9 stretches from OpenStreetMap Overpass (`amenity=charging_station|fuel|toilets`, ODbL 1.0, commercial brands replaced with invented coastal names), shown on the stretch minimap with plain `E` proximity actions (`Charge here`, `Charge / fuel here`, `Use restroom`, `Unplug`). Driving away unplugs automatically without gating. Automatic off-lane pull-in on `G` is not wired because `streets/driver.gd` only follows lane-centerline routes (`_ends()` projects goals onto traffic lanes and `_ride_along()` stops on-lane); off-lane turnout/bay approach, bay parking, and lane-rejoin steering would need to be added to `driver.gd` / `network.gd` first. Verified by `tests/trip.gd` (30 checks).
- Save schema v2 (`places/bixby/game/older.gd` + `Keep` v2) and `T` 17-stop list (`story/hud.gd`, `story.gd`, `journey.gd`): upgrades older story v1 saves seamlessly (preserving wallet/stamps and populating `applied_legs`), imports Malibu v1 (`ATUMKEEP`) and raw v0 (`Keep.stored_var`) envelopes plus Road v1 saves strictly read-only without changing a single source byte, and politely refuses newer save versions (`v3+`, `Keep.NEWER`) without overwriting them. Pressing `T` opens a plain list of all 17 stops with `"Start here"` on earned loadable stops. Verified by `tests/saves.gd` (32 checks), `tests/trip.gd` (30 checks), `tests/story.gd` (123 checks), `tests/start.gd`, `tests/crossing.gd`, `engine.py`, and engine `tests/circles.py`, `tests/shader_pictures.py`, `tests/anka_trip.gd` (54 checks), `tests/anka_browser.gd`.

The next version puts three things together: the trees of the way to breakfast, the second pass of Bush Street, and the needs, pay and saves of the trip (branch `feat/the-trip-is-alive`).

A scene of `journey.json` may name `looks`, a script that says what its streets are made of and how far they are shown (Bush Street: `story/places/sf_bush_looks.gd`). Its `parcels` bring the scans and whole cars; of cars that also stand near the start the light copy is in the first download, and the parcel brings the rest (`Later.bring` with `proof`).

The page carries every script at the top that the story reads (`story_web.py`, `keep_top`): `older.gd` for older saves.

The Chrome check now expects of `N` what the trip promises: some 720 km from Santa Monica to Fort Point and their road pay, each once.

## Returning to a stop · 28 December 2026

Entering a town from another scene and skipping the approach inside it share one leg. Older `visit:` entries still count. The story saves before the curtain, disconnects a charger only on successful travel and uses the road's entry stretch when revisiting its first stop. The stop list cannot start a second transfer during a restore. Only the current stretch's services are searched for interactions and pins.

Keep can report a damaged primary and return a usable reserve in the same read. Restore that reserve before the first autosave. If a native story save needs an absent stretch, the opening town can be explored but the slot stays protected. Legacy road import takes an explicit prefix. A Malibu save must be visible to the reader, and the two native projects have separate user directories.

The headless story now checks the lamps after dark, sleeping across midnight and the restored latitude. The café and its recordings check `Later.whole` on a return visit because a dropped pack leaves a directory behind. Pin Atum World `65780b4c` before the browser return trip. This review keeps the earlier pin in place for the coordinator. The three packaged highway stretches contain three restroom records and no charger or fuel stop. The other service records require further stretches.

## Arriving and skipping · 28 December 2026

- The curtain of a journey lifts when every place that is mounted says it is whole (`around`) and four pictures in a row took less than 50 ms, after six seconds at the latest (`_settled` in `story.gd`). A place that brings its neighbours or its street some pictures later only has to keep a variable `around`.
- `N` counts the miles and the pay of the road it leaves out, and the stops on it: `trip.skip_leaves` in `journey.json` names what is left at least on arrival. What was better stays, and the stops cost nothing.
- `story_browser_check.mjs` reports the longest picture behind the curtain apart from those after it.
- Pinned to Atum World main after #98, whose architecture test now knows the shaders for painted walls and sash windows.

## Fort Point is a place · 28 December 2026

- The scene `sf` is no longer a model street. It is a road of one stretch, `data/story/sf_fort`, built as the stretches of Highway 1 are (`sources/stretches/sf_gate/README.md`), so the engine brings its ground, streets, sea, hills and sound; its id, both stops and their saves stay. The visitor arrives at the top of Long Avenue, drives down round the bend onto Marine Drive, where the bridge opens, and parks where the road turns round before the fort.
- A road scene may now have `parcels` and `extras` as a city has: `story.gd` brings the parcels before it stages the road (`_stage_road_candidate`) and mounts the extras on the road's ground (`_mount_road_extras`). Fort Point's extra is `story/shells/sf_fort_point.tscn` with `story/places/sf_fort_point.gd`: the bridge, the fort, boulders, posts and chain, floodlights, and `around` for the curtain. Its walls are boxes that nobody sees.
- The stop `fort-point` lies at the sea wall east of the fort, `[-157.5, 3.6, -139.0]` in the stretch `fort_point`, 45 m round as before. An old save in `sf` wakes on the entry lane of Long Avenue.
- Pinned to Atum World `feat/golden-gate` as a candidate (`engine.py candidate`): `streets/suspension.gd`, `sea.tint()`.
- Checked: `tests/story.gd`, STORY OK with 131 checks. The other checks and the story's page in a browser are still to run.

### Second pass · 28 December 2026

- A place says its own plants and parked cars in `place.json` under `look` (`plants`, `cars`), and `story.gd`'s `_road_look` hands both on to the road as `onward/road.gd` takes them. Fort Point's are the coast's pack with cypress and coyote brush, and `res://assets/cars`. A place without these words gets what it had.
- The scene's `parcels` grew by `res://assets/stones/boulders` (the engine's pack, carried here with `engine.py add`), `res://assets/plants/big_sur` and two cars, `defender_110` and `wrangler_jk`.
- For the page: these packs hold pictures that are read at run time (`*.webp.bin`, `*_relief.jpg.bin`, `far.bin`, `far_n.bin`, `*.leaf.bin`, `*.bark.bin`, the fort's `brick.jpg.bin`). Unpacked they cost 336 MB of graphics memory in Chrome; packed with the engine's `pictures_pack.gd -- --pad4 FOLDER...` the place alone needs the number in `sources/stretches/sf_gate/README.md`. `sources/stretches/sf_gate/views/place_page.sh` shows the call. It also halves the plants' far picture there (`--resize far.bin:768:1280 --resize far_n.bin:768:1280`), which is 8 MB. `tools/story_web.py` does not yet do it for these folders.
- The place script reads the fort's brick through `pictures.gd`, plain or packed.


## Fort Point, below the bridge · 28 December 2026

- Scene `sf` is the real place now: a stretch of open country of its own (`data/story/sf_fort`, made by `sources/stretches/sf_gate`), which travels as one parcel of a scene. The model street is gone; both stops keep their ids.
- `story_browser_check.mjs` stops there, looks at it from five spots (`gate-*.png`) and tells its frames. `storyState.beside` names the extras that are drawn.
- Not yet run at this commit: the page in Chrome with the parcel. The shader list has to be recorded anew, since `strand.gdshader` is new.
- Assembled with the poles, wires, signals and parked cars on the way to breakfast (`feat/dewey` 6b91bac2). Engine candidate `feat/to-the-bridge`.

## Fort Point transition review · 28 December 2026

A saved road position belongs to a stretch. The former city scene had none, so both the car and the traveller now start on the entry lane and keep their seat, wallet, miles and stamps. A current save still uses its own position. The same rule runs after the web curtain and on a local load.

A road extra belongs to its declared `stretch`, defaulting to the entry stretch. When the origin changes, the story removes the old shell and solids and mounts the new stretch's extras. This is a handoff at a stretch boundary. A landmark that must remain visible across a seam would need continuous placement across both stretches.

The old road held all of its wet materials after departure, and the scene parcel stayed in memory. The story now gives each road its own materials and drops departed road parcels unless the next road also needs them. Highway 1 uses five layers of ground and the fort four. The browser releases the CPU images after building the array and must ask again for those channels when staging another road. GPU channels remain available between roads. A failed staging attempt still leaves the old road in play. The three Bush Street cars now bring just the body when the initial download already has both light copies and the sheet, removing 2,126,157 bytes before compression.

The road and parcel policy stays here because the story owns the save, scene list and download schedule. A second game moving between separately staged roads would justify moving that handoff upstream. The engine's existing shell ground, resource packs, material builders and traffic were sufficient.

Run `tests/fort_point.gd`, `tests/story.gd`, `tests/saves.gd`, `tests/trip.gd`, `tests/sf_hotel.gd` and `tests/streets_solid.gd` with Godot headless from the Bixby project. Run `python3 places/bixby/tests/story_parcels.py` for the first download and later car parcels. The headless review does not measure GPU residency or page performance. Re-export and check both road directions on the page before publishing.

Passed locally with Godot 4.7.2 using an existing import cache and the loose Fort Point pictures as delivered in its parcel. The story made 131 checks, saves 45 and trip 31. Fort Point, the hotel, the parked-car parcel fixture and the 17,533-wall street test passed. The street test's bump handler now records only the speed it checks, so its callback no longer holds the driver alive. A separate headless probe exercised the web branches with local bytes, including cancellation, duplicate requests, reloading a dropped pack, and the five-layer to four-layer to five-layer change. This did not exercise browser networking.
- Astra's review of this batch is in: old saves of the model street wake on Long Avenue, extras of a road follow their own stretch, parcels and materials go with the road. Of the ground's pictures that were let go only those come again that the next place's `look.ground` names.
- How one arrives is part of a stop. Set down on foot at a stop, somebody stands at the stop itself and faces what `look` names in `journey.json`: at Fort Point the bridge from the sea wall. The car waits 13 m off on the loop, from where the fort's corner hides the bridge. The bay at Bubuey's gives its own direction to the anchor (`make.py`), so a car set down there looks at the café and not into the side of a parked van. `tests/story.gd` and `tests/fort_point.gd` hold both.
- The browser's shader list was recorded anew for this version (538 programs), and the pin is Atum World's main, #99.

## Highway 1 has plants and a roadside · 28 December 2026

On branch `feat/highway-alive`, Atum World `bc976d11` (its branch `feat/highway-alive`, not yet in its `main`). It stands on the Bixby stretch only; the other 14 follow when this one is accepted. Views, photographs, every number and what is still wrong: [the views' notes](../places/bixby/sources/road/views/README.md).

- **Plants.** `look.plants` in `game/data/place.json` names the Big Sur plants for the road again, and `look.plants_web` lays a leaner profile over it in a browser: scrub in squares of 96 m, trees to 1,600 m in squares of 384 m, one variant of each kind (`variants`, new in the engine's grove). `story.gd` merges the two in `_road_look`. Far cover stays with the far pictures.
- **The roadside** is new in the engine: `tools/streets/roadside.py` writes a stretch's `roadside.json` from its network and its ground (`sh sources/rebuild.sh STRETCH verge`), and `streets/roadside.gd` lays it: a gravel verge with a ragged edge, grass tufts, W-beam rails on wood posts where the ground falls 4 m within 9 m, delineators closer in curves, stones at the feet of cut banks. `story.gd` calls `Roadside.along(road, look.roadside)` in `_lay_roadside`. OpenStreetMap has no rail on these stretches, so rails stand by rule (I, V), not by survey. The rules with their sources are in `sources/road/roadside.json`.
- **Measured** in Chrome on the Mac mini at 1280 × 720, Bixby, against the same page without both: 76 to 152 more draws in five views, at most 161 more at any place on the drive (allowed 200); 32 to 36 MB more graphics memory (allowed 60); 55 mph over 5,781 m with a median of 16.7 ms and no frame over 50 ms (worst 49.8). The parcel is 15 MB of plants, shared with Fort Point, and 6.3 MB of stones (allowed 25).
- **Not measured:** the footprint of the story's own page with the compressed ground, the other stretches, a MacBook Air.

What the story's page (`tools/story_web.py`) has to do, which is not done here:

1. Ship each stretch's `growth.bin` and `roadside.json` with the stretch, and name both where a stretch's files are listed for the store.
2. Give the highway scene the parcels `res://assets/plants/big_sur` and `res://assets/stones/boulders`, pictures packed as at Fort Point with the far atlas at half size (`ATLAS=768:1280` in `sources/road/views/road_page.sh` is what was measured).
3. Record the shader list anew: `streets/roadside.gdshader` is new, and the plants' shaders now compile on the road.

Nothing was changed in `onward/stretch.gd` or `landscape/land.gd`, and no hook is needed there: the roadside hangs on a stretch as a child and asks the road for heights.

### Tones by numbers · 28 December 2026

Atum World `081a2c41` (branch `feat/highway-alive`). Beside the photograph of 1 June 2016 from the lookout, the scrub on the hill was four times too bright, the sea turquoise, the cliffs grey, and a pale band lay beside the road. The engine's ground now takes `green`, `dry`, `stone` and `brightest`, its plants `tone`, its sea `white`; the place's numbers are in `game/data/place.json` (`look.ground`, `look.plants`, `look.concrete`, `look.dirt`, `sea`), each set so that a patch in Chrome has the photograph's numbers. The scrub on the hill is 68 72 61 where the photograph has 66 69 57 (before: 126 130 94). The verge thins out over 5 m, and the stones at the banks are out.

No draw and no picture more: 76 to 138 draws and 26 to 27 MB of graphics memory in five views (29 MB at the drive's highest) over the page without plants and roadside, the drive at 55 mph with a median of 16.7 ms and no frame over 50 ms. `tests/story.gd` passed with 132 checks on the state before the verge was broadened, which changed data only. What is still wrong is listed in [the views' notes](../places/bixby/sources/road/views/README.md).

`story.gd` reads two more words of the place for the highway's finishes, `look.concrete` and `look.dirt` (`_tone`). The story's page has nothing new to pack for this step.


### Second pass · 28 December 2026

- A place says its own plants and parked cars in `place.json` under `look` (`plants`, `cars`), and `story.gd`'s `_road_look` hands both on to the road as `onward/road.gd` takes them. Fort Point's are the coast's pack with cypress and coyote brush, and `res://assets/cars`. A place without these words gets what it had.
- The scene's `parcels` grew by `res://assets/stones/boulders` (the engine's pack, carried here with `engine.py add`), `res://assets/plants/big_sur` and two cars, `defender_110` and `wrangler_jk`.
- For the page: these packs hold pictures that are read at run time (`*.webp.bin`, `*_relief.jpg.bin`, `far.bin`, `far_n.bin`, `*.leaf.bin`, `*.bark.bin`, the fort's `brick.jpg.bin`). Unpacked they cost 336 MB of graphics memory in Chrome; packed with the engine's `pictures_pack.gd -- --pad4 FOLDER...` the place alone needs the number in `sources/stretches/sf_gate/README.md`. `sources/stretches/sf_gate/views/place_page.sh` shows the call. It also halves the plants' far picture there (`--resize far.bin:768:1280 --resize far_n.bin:768:1280`), which is 8 MB. `tools/story_web.py` does the same for the parcels of a scene.
- The place script reads the fort's brick through `pictures.gd`, plain or packed.

## The car pulls in (`feat/one-trip`, Atum World `3dc99dd2`) · 28 December 2026

- Engine (`addons/anka_world/streets/parking.gd`, `driver.gd`, `ride.gd`, `traffic.gd`): plain-data roadside stops and automatic kerb-side turnout derivation (`Parking.turnout()`), checking `ground.body_clear()`, water, cross-slope, grade, `traffic.parked` bays, and driving lanes; declines (`no_shoulder`) rather than stopping in a busy lane. Pull-off and rejoin follow a $C^3$-smooth septic lateral transition on a local-origin cubic B-spline with turn signals, TTC gap checks, live `seen()` exposure so passing traffic clears without contact, and immediate player takeover on manual input.
- Story (`places/bixby/game/journey.gd`, `story.gd`): `G` autopilot stops automatically when battery or a need drops below autopilot thresholds, choosing the last reachable charger before reserve runs out (or nearest ahead stop for body needs), announces the reason in one line, charges/services in the bay, signals and rejoins after. Pressing `G` while pulling in refuses that stop and drives on without asking again until the next stop.
- Headless metrics & checks:
  - Engine `tests/anka_parking.gd` (32 checks): RH straight (`a_lat 0.95 m/s²`, `j_lat 1.34 m/s³`, `pull 5.17 s`, `0` contacts, parked car respected, passing & blocking traffic handled) + LH winding 6%-sloped road (`a_lat 1.14 m/s²`, `j_lat 2.22 m/s³`, `pull 5.30 s`, water avoidance, manual takeover, no-shoulder pass-by).
  - Real Highway 1 `places/bixby/tests/pull_in.gd` (18 checks, `point_sur`): low-battery `G` run refusing stop 1 and charging at stop 2 (`14% → 100%`, `1` stop, `max_a_lat 1.27 m/s²`, `max_j_lat 2.47 m/s³`, `pull 5.03 s`, `join 4.82 s`, `0` contacts).

## The whole 75 km of Highway 1 in the page (`feat/one-trip`, Atum World `4c1eb321`) · 28 December 2026

- **Shared `parts/` across versions** (Atum World `tools/play/web/publish.mjs`, `onward/later.gd`, `tests/page.mjs`): hashes each folder and `.pck` parcel under `parts/` into its own immutable `part-<hash>/` folder and publishes a map in `window.atumParts` (preserving string fallback). Updating a script or single place leaves all unchanged stretches, scans, and parcels at the same URL and on-disk folder so browsers and slow lines never re-download them.
- **Cached multi-stretch export** (`places/bixby/tools/story_web.py`): reads any contiguous prefix of stretches from `data/road.json` via `--stretches` (defaulting to game's `data/stretches`, then `~/wanderlust/places/bixby/game/data/stretches`), caches each stretch by content hash (`--cache`, `--pack-stretch`), omits browser-unused `growth.bin`, `far.*`, `town2*`, and 3,317 out-of-`own` `town/*.glb.bin` sections, and slims+unpacks the remaining 8,608 `town/*.glb.bin` sections for Brotli-9 (`260 MB → 127.7 MB` wire, zero visual change). Total across all 15 stretches (`s3tc`): `689.1 MB` raw → `620.9 MB` wire (`41.4 MB`/stretch avg: `380.4 MB` DXT5 ground+floor, `127.7 MB` GLBs, `94.7 MB` `land.bin`, `18.1 MB` other). Reaching ≤ 20 MB/stretch requires a visual/format decision (e.g., half-res `ground.webp` or BasisU/KTX2).
- **Real Highway 1 stops, zero double-counting, cross-stretch `G` + Nepenthe charger** (`data/journey.json`, `journey.gd`, `story.gd`, `story/hud.gd`): `gorda` enters `big_sur` at `plaskett` (`[220.7, 60.8, 1950.0]`), `julia-pfeiffer` sits on `mcway` (`[-1232.8, 73.9, -837.2]`), and `bixby` sits on `bixby` (`[-66.0, 87.0, -166.0]`); `N` enters at `plaskett` and jumps stop-to-stop via `road.start()` (with 3-stretch local checkout fallback to `point_sur`), subtracting persisted `leg_driven_m` so driven and cut mileage never add twice. `G` drives north across joins, looks ahead into the next stretch for services (prioritizing EV `charge` over `fuel` and using `road.height_at(x, z)` so Ventana Ridge's 280 m elevation projects onto Cabrillo Highway), and uses the real OSM Ventana Ridge charger (`nepenthe_charge_1`) when crossing from `partington`. Verified by `tests/road_75km.gd` (16 checks: `ahead=true crossed=true charged=true batt=100% rejoined=true`), `tests/trip.gd` (38 checks), `tests/story.gd` (128 checks), `tests/saves.gd` (32 checks), `tests/pull_in.gd` (18 checks).
- **Lossless terrain buffer cut** (Atum World `landscape/land.gd`, `tests/anka_underfoot.gd`): culls fully submerged cells (`< water - 3 m`), compacts vertices to referenced corners only, and emits a bit-exact stitched vertical `PRIMITIVE_TRIANGLE_STRIP` in `gl_compatibility` (~3× smaller IBO, ~20–28% smaller total `glBuf`: `point_sur+little_sur` overlap `280.6 → 201.8 MB` (`-78.8 MB`, GPU footprint `1,500 → 1,439 MB`), `little_sur+bixby` `246.2 → 184.5 MB` (`-61.7 MB`), `bixby` evicted `156.4 → 124.6 MB` (`-31.8 MB`, GPU `1,289 → 1,250 MB`)). Fixed-view Chrome before/after pairs (`far_hill`, `verge`, `cliff`, `steep_bank`) saved in `~/Wanderlust-native/work/neon/land_compare/` (note: `before` captured at 8:16 AM in `--mode road`, `after` at 9:37 AM in `--mode full-road`).
- **75 km Chrome memory run (`places/bixby/tools/road_memory.mjs --mode full-road`, all 15 stretches / 14 joins, `errors=0`)**:
  - `dpr=2`: `01_plaskett` `2,071 MB` (`842` Tab + `1,229` GPU) → peak `3,014 MB` on 3-stretch overlap `12_molera [big_sur+molera+point_sur]` (`1,384 + 1,630 MB`) → `final_bixby_evicted` `2,478 MB` (`1,228 + 1,250 MB`). GPU shows zero leak across all 14 joins (`1,229 → 1,250 MB`, `119` textures, `210.3 → 199.8 MB` `glTex`, `119.7 → 124.6 MB` `glBuf`); Tab grew because WASM linear memory hit `494.8 MB` peak during 3-stretch overlap and never shrinks. Median frame `16.7 ms` at all 15 stretches; join worst frames `50–167 ms` on most joins, spiking to `333–750 ms` on `nepenthe`/`big_sur`/`molera`/`point_sur`/`big_creek` (goal `< 1.6 GB` footprint and `< 100 ms` all joins not yet met without reducing 3-stretch overlap / WASM peak / ground size).
  - `dpr=1`: `01_plaskett` `1,799 MB` (`827 + 972 MB`) → peak `2,693 MB` on `11_big_sur` (`1,360 + 1,333 MB`) → `final_bixby_evicted` `2,249 MB` (`1,262 + 987 MB`; zero GPU growth `972 → 987 MB`, `117` textures, `174.3 → 163.9 MB` `glTex`, `119.7 → 123.8 MB` `glBuf`).

## Two-stretch cap, piecewise streaming, and 4 ms join budgeting (`feat/one-trip`, Atum World `2bcd4b3c`) · 28 December 2026

- **Memory cap & piecewise reading** (Atum World `1da6263f`, `01244865`): `onward/road.gd` caps live stretches to `max_stretches = 2` on web, evicting the farthest behind stretch (`release_memory()` + `queue_free()` + 2-frame settle) *before* fetching the next; `Stretch.Reader.begin_remote()` streams one big file at a time straight to GPU (0 MB MEMFS); `courier.js` inflates `land.bin` via worker `DecompressionStream('deflate')`, splits 16-byte ATEX headers off the main thread, and immediately detaches JS buffers via `ArrayBuffer.prototype.transfer(0)` (`jsHeap` stays `111–151 MB` vs `287 MB` prior); `footing.gd` uses a sparse `_over` dictionary instead of copying `ground.y` (~65–70 MB live WASM saved across 2 stretches); `dash.gd` and `chart.gd` apply a 5 cm 2D collinearity prune (`big_sur` `161,073 → 15,275` pts, saving `~70 MB` GPU + `~50 MB` WASM).
- **Join budgeting & root cause of `6,166 ms` at `13_point_sur`** (Atum World `4431c7af`, `e6e584f7`, `2bcd4b3c`, Wanderlust `story.gd`): the `6,166 ms` frame was caused by `road.gd:cross()` invoking synchronous `one.fill(body)` on a still-`_hidden` stretch whose `Land._make_inline()` executed un-inlined `emit_vert.call()` lambdas across ~200 remaining pieces (not shaders, GC, or swap). Fixed via `Land.near_complete(1600 m)` + `Town.complete_near(400 m)` + `fill_near(64 m)` + inlined `_PieceBuilder`, worker `land.bin` inflate (`82.8 → 7–12 ms`), incremental `Network.Loader`, split `bed_upload`, deferred `hud.show_streets`, and skipping `road.follow()` on the `did_cross` frame.
- **Missing shader programs**: `mcway` is the only stretch with a waterfall (`falls.json` / `water/fall.gd`). Its **10 shader programs** are missing from `story_programs.json.xz` (`missed: 0 → 10`, `programs: 445 → 455`, `1,933.3 ms` compile stall at `09_partington` during 110 mph drive). All other 14 stretches had `missed = 0`.
- **Full 75 km Chrome `dpr=1` results (`road_memory.mjs --mode full-road`, 0 errors, `maxStretchesSeen=2`)**:
  - **Memory**: `after_start` `1,529 MB` → `01_plaskett` `1,770 MB` → peak **`2,195 MB`** at `13_point_sur` (`964` Tab + `1,231` GPU, WASM flat at `286.3 MB` alloc / `263.1 MB` committed, `js 131.4 MB`, `glBuf 261.6 MB`, `glTex 265.5 MB`) → `final_bixby_evicted` **`1,978 MB`** (`998 + 980 MB`). Cuts peak by **`-498 MB`** vs prior `dpr=1` (`2,693 → 2,195 MB`) with zero visual change.
  - **Join frames**: 55 mph **`<= 83.4 ms`** across all 14 joins (`0 > 100 ms`; `10_nepenthe 83.4`, `11_big_sur 83.3`, `12_molera 66.7`, `13_point_sur 50.0` on final build); 110 mph **`<= 100.0 ms`** on 13/14 joins (`09_partington` `1,933.3 ms` from the 10 unrecorded McWay Falls shaders).
- **Unbuilt two-picture ground proposal (`half-res` whole stretch + `full-res` within ±300 m of Highway 1)**: measured across all 15 stretches (`ground.webp` at 1 m/px DXT5+mipmaps averages `35.53 MB/stretch`, 2-stretch overlap peaks `87.5 MB` on `partington+nepenthe` and `82.0 MB` on `molera+point_sur`):
  - **Axis-aligned bbox (`AABB`)** around Highway 1 ±300 m: averages `25.81 MB/stretch` (`-9.72 MB/stretch`, `-17.1` to `-22.6 MB` GPU on worst 2-stretch overlaps) — wastes diagonal corners.
  - **Oriented rectangle (`OBB`)** rotated to Highway 1's bearing (single 2D affine UV in `ground.gdshader`): averages `16.75 MB/stretch` (**`-18.78 MB/stretch`**, **`-43.5` to `-47.4 MB` GPU** on worst 2-stretch overlaps: `partington+nepenthe` `87.5 → 41.1 MB`, `nepenthe+big_sur` `87.3 → 39.9 MB`, `molera+point_sur` `82.0 → 36.3 MB`), plus ~50–55% wire cut on `ground.webp` (~11–12 MB/stretch).
  - **Tiled / road-following `600 m` strip**: averages `14.18 MB/stretch` (**`-21.35 MB/stretch`**, **`-47.9` to `-52.8 MB` GPU** on worst 2-stretch overlaps).

## Merged `feat/to-the-bridge`, compressed `Land`, 15-stretch recorder, and Chrome `G` pull-in (`feat/one-trip`, Atum World `4156d622`) · 28 December 2026

- **Seam-free `Land` attribute compression** (Atum World `4156d622`: `landscape/land.gd`, `onward/stretch.gd`, `tests/anka_underfoot.gd`): compresses `gl_compatibility` terrain VBOs (`20 → 12 B/vert`) using `Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES` with two unreferenced anchor vertices per piece fixing `X/Z` to `[0, 257 * cell]` (`0.000 m` grid error because `65535 = 255 × 257`) and `Y` to `[y0, y0 + 510]` on 2 m steps with bin-center pre-snap (`<= 0.03 mm` ULP border seam, `<= 3.9 mm` height quantization) plus tight `custom_aabb`. Six stationary before/after/10× diff views at hour `10:00` (`far_hill`, `piece_border`, `stretch_join`, `verge`, `cliff`, `steep_bank` in `~/Wanderlust-native/work/neon/compress_compare/`) show zero seams (`stretch_join` `p99.9 = 2/255`, `>30: 0.00%`); `glBuf` drops **`-29.1` to `-60.8 MB`** (`255.5 → 194.7 MB` at `13_point_sur`) and GPU `footprint` drops **`-48 MB`** (`1,233 → 1,185 MB`). On the merged `feat/to-the-bridge` page, `dpr=1` peak combined footprint is `2,260 MB` (`1,075` Tab + `1,185` GPU; `+71 MB` boot baseline from `feat/to-the-bridge` + 56 additional programs moved WASM from `286.3 → 343.5 MB` at `11_big_sur`).
- **15-stretch recorder** (`places/bixby/tools/story_browser_check.mjs --mode road`, `story.gd` `storyDebug.lookAt()`): visits all 15 stretches south→north, looks at McWay Falls, bridges, houses, and Bixby overlook, and checks `little_sur → bixby` crossing & eviction in **`141 s`** (28/28 checks, 0 errors). Verified locally with its recorded 535-program list (not committed): full 15-stretch 110 mph drive hit **`missed = 0`, `waited = 0`, `errors = 0`**, and **`14/14` joins `<= 100.0 ms`** (`09_partington` `1,933.3 → 66.7 ms`).
- **Assembled 15-stretch page sizes** (`places/bixby/tools/story_web.py` default 15 stretches + `publish.mjs` content-addressed `parts/`): first download unchanged at **`63.2 MB`** (`.br`); total on disk **`2,453.8 MB` (`2.29 GiB`)** (`1,636.7 MB` plain + `817.1 MB` `.br`; `2,012.3 MB` in `parts/data/stretches/`). First send at `100 kB/s`: `~6.8 h` plain+`.br` (`~2.3 h` `.br`-only); later send touching only `v-*`: **`206.6 MB` plain+`.br`** (`~34 min`) or **`63.2 MB` `.br`-only** (`~10.5 min`).
- **Chrome `G` pull-in, charge & rejoin**: tested at `molera_fuel_1` (`dpr=1`, 0 errors): full `drive → approach → pull_off → parked:chg → wait_gap → rejoin → drive`, `18.9% → 100%`, frames `16.7 ms` median / `16.8 ms` p95 / `0 > 100 ms` (`max`: `66.6` pull-in, `33.4` charge, `16.8` rejoin).
- **What two places share stays**: `_unmount_road(next_road, next)` keeps a parcel that the next scene needs too. Fort Point got the parked `defender_110` in its second pass, Bush Street has it as well, and it had been fetched and thrown away again on the way there (found by the page's check: "Can't open pack-referenced file").
- **Page of 28 December, 10:12 (`5fb0c8aa`), all 15 stretches, Chrome on the M2 mini**: 583 shaders recorded, none missed afterwards. Story: 29 checks, no errors, median 16.7 ms, one frame of 117 ms at 47 m on Dewey Street, Fort Point's second pass at most 67 ms, Bush Street 533 ms behind the curtain; footprint 1,024 + 975 MB. First download 63 MB, all of it 833 MB. Road: 30 of 31 checks; the jump to `mcway` while its download was already under way stayed behind the curtain for 45 s (the review's second finding, mended on `feat/one-trip`).
- **What two places share stays**: `_detach_road(next_road, next)` keeps a parcel that the next scene needs too. Fort Point got the parked `defender_110` in its second pass, Bush Street has it as well, and it had been fetched and thrown away again on the way there (found by the page's check: "Can't open pack-referenced file").

### Astra review fixes & throttled jump verification (`9cbf8d76`) · 28 December 2026
- Fixed all 10 review findings (Atum World `9cbf8d76` + Wanderlust `feat/one-trip`), each proved failing on old code before fixing: remote `_reader` cancellation on `start()`/`fill()`/`bring()` + `cancel_bring()`, 2-stretch cap across explicit jumps, exact-stretch save restoration with `Keep.SHUT` protection, `_detach_road()`/`_free_road()` ordering around `ride.carry_over()` and `_fill_town()`, paid `Trip.consume()`/`Trip.sleep()` autopilot service handling (no charge/fuel match for hunger/thirst/rest), `driver.rescue()` during parking states, `courier.js` invalid-deflate raw fallback, neutral opt-in defaults (`Land.compress_vertices = false`, `Road.max_stretches = 0`), and split `< 110 s` 75 km tests (`road_75km.gd` 42 s, `road_charger.gd` 96 s uninterrupted cross-stretch `G` drive).
- **Chrome `2.0 MB/s` throttled run (`68.4 s`, `0` errors)**: Scenario 1 (`T` current stretch during download) `0.92 s`; Scenario 2 (jump to stretch being fetched) `15.02 s`; Scenario 3 (far jump with 2 resident) `15.72 s`; `maxStretchesSeen = 2`, `maxCurtain = 15.72 s <= 20 s`, `maxNonCurtainFrame = 16.8 ms`.

### Astra round-2 fixes (A–G) & expanded OSM services (`ae806ce2`) · 28 December 2026
- Merged `5fb0c8aa` (preserving shared parcels in `_detach_road`) and fixed A–G across Atum World `ae806ce2` and Wanderlust `feat/one-trip`: cross-road `trim_to_current()` before staging Fort Point, occupied-ground protection in the 16 m seam band (`road.occupy()`), `Keep.aside()` + autosave resumption after deliberate travel with plain-word notice, `_prepare_town()` before detaching on failure, `E` guard during active automatic service (unplug kept), ordered `Trip.urgent_needs()` fallback, native threaded `_evict_wait` fix (`country` 185 s + `streets` 166 s green with 0 skips), and **61 drivable OSM Highway 1 stops** (7 off-road dropped by `Parking.turnout()`).
- **Chrome `2.0 MB/s` 5-scenario run (`126.0 s`, `0` errors)**: S1 `0.94 s`, S2 `15.11 s`, S3 `15.77 s`, S4 hungry `G` food stop (`33.87 s`, `food 15 -> 45.2`, `cash 5000 -> 4775`, rejoined), S5 Big Sur 2 resident → Fort Point (`14.38 s`, `trimmedTo1=true`, `peakBothRoads=2`); `maxStretchesSeen = 2`, `maxCurtain = 15.77 s <= 20 s`, `maxNonCurtainFrame = 66.6 ms`.
- A stop is named by its place and kind (`Big Sur Valley · Pine Camp`), without a number: `services.py` tells them apart by `id`.

### The roadside under Astra's road, and rails that stop a car · 28 December 2026

Merged `origin/feat/the-coast-alive` of the game and of Atum World (`ae806ce2`); the pin is Atum World `ee64371e` on `feat/highway-alive`. `_lay_roadside` is called where both `_commit_road_candidate` and `_open_road` take the new road, after `_detach_road`. A roadside is a child of its stretch, so it goes when the stretch is let go and is laid anew when `came` tells of it; nothing of it is kept by the story.

Rails are walls now: `Roadside.along` hands each stretch's rails to its ground (`footing.add_walls`), one wall for each span between two posts, as high as the beam. The two spans at each end, which go down into the ground, stop nobody.

`tests/roadside.gd` (in `tests/checks.json`) holds the story's road to two stretches as a browser does and checks: Bixby has one roadside and no stones; the car, driven at five rails at 12 m/s from the lanes, is stopped by each and gets no further than a metre; after a jump to Little Sur and one to Point Sur at most two stretches are held, each has one roadside if it has a sheet and none else, and Bixby's is gone with Bixby; back on Bixby it is laid again with the same counts; when the road goes, no roadside is left. 29 checks.

## Plants and the road's edge on all 15 stretches of the story's page (`feat/highway-alive`, Atum World `aabb2c1d`) · 28 December 2026

Every stretch has a `roadside.json` in Git (`.gitignore` lets it through, `store.json` leaves it out of the packs) and its `growth.bin`. `tools/story_web.py` lays both beside each packed stretch outside its cache key and adds the plants' folder as a parcel of `big_sur` (`journey.json`). `tools/road_memory.mjs` has `--bare` (the same page without plants and roadside, `window.atumBare`), `--mode views` (stills from `views.json`, the game's panels off with the debug word `plain:1`) and prints draws.

Two faults found in the page and mended: tree squares of 384 m against stretches 192 m apart (now 192, checked in `tests/roadside.gd`), and streamed stretches that came without plants and roadside (Atum World `aabb2c1d`). The 110 mph drive runs without an error and holds two stretches, but **does not meet the budget**: numbers, the sheet and what two more photographs say are in [sources/road/views/README.md](../places/bixby/sources/road/views/README.md), third step. Next: spread the arrival of plants and roadside over frames, fewer draws for far trees, a tone for Point Sur's plain, more blue in the leaves.

Checks: `tests/roadside.gd` 30, `tests/story.gd` 132, engine `tests/anka_browser.gd`, `tests/roadside.py`.

- **Page of 28 December, 11:26 (`9cbeb298`)**: the review's faults mended. 29 story and 31 Highway 1 checks in Chrome without an error, the jump to `mcway` arrives, no shader missed. Numbers in PROJECT_STATE.md.

Highway 1's plants and roadside, fourth step (28 December 2026, Atum World `7bc0ea85`): arrival in pieces, a survey kept only near the road, far trees in fewer draws. Median 16.7 ms and draws inside the budget on all 15 stretches; memory and a few long frames are not: the table, the causes and the open faults are in `places/bixby/sources/road/views/README.md`.
### From Bubuey's to the sea, assembled · 28 December 2026
- Berkeley Street, Olympic Boulevard, 14th Street, Santa Monica Boulevard, Ocean Avenue, the California Incline and the first kilometre of Pacific Coast Highway are driven in the page (`v-9ed640f4a912`), from the streets' own data (`sources/streets/sm/README.md`). A jump inside a town goes behind the curtain, into the lane that leads on. `tools/story_browser_check.mjs` (4b) looks at the way, so that its shaders are recorded: a new part of the trip has to be added there, or it ships with neither shaders nor pictures.
- **Page of 28 December, 14:30, Chrome on the M2 mini**: 40 story and 31 Highway 1 checks, no errors, none of 687 programs missed.

After the review of 28 December a saved trip more than `AFAR` (250 m) from a town's entry opens like a journey on a page, and every curtain in a town waits until `_places_whole()`: the sections of the town within 160 m, every place within its reach, the streets and the bay. `storyState.stood` tells the check in Chrome whether that was so when it lifted.

### Dewey Street frame-spike fix & start-of-story footprint (`ccf35e57`) · 28 December 2026
- Diagnosed and eliminated the ~117 ms warm (~350 ms cold) Dewey Street frame spike on `KeyG` / first 200 m via Atum World `6ccd2aa4`..`ccf35e57` (binary min-heap A* in `network.gd`, O(V+E) `fits()` + score-first lazy `_lane_for()` + deduped `_rejoin()` route in `traffic.gd`, `_ends` reuse + loose-lane caching in `driver.gd`, boot `fits()` warmup in `sm_streets.gd`, 3 ms budgeted `WayBack.think()` + allocation-free `footing.body_clear()`, and 3 ms incremental bit-exact `hedges.gd:_leaves_step()`). Zero visual changes; covered by `tests/anka_contact.gd`, `tests/anka_hedges.gd`, `tests/anka_streets.gd`, and `tests/run.sh streets`.
- **Chrome `dpr=1` (0 errors, `ahead.missed=0`)**: `45 m` bucket (`10.9 m` `KeyG`) dropped from `117–158 ms` warm (`~350 ms` cold) to **`50.0 ms` warm / `50.1 ms` cold** (`0–102 m` warm `0 > 50 ms`; `33.8 m` rejoin `70.8 → 16.8 ms`).
- **Start-of-story footprint breakdown (`dpr=1`, Dewey room, `526 MB` Tab + `894 MB` GPU = `1,420 MB`, measurement only)**: GPU `IOAccelerator` (`303 MB`) matches tracked WebGL2 resources (`191.7 MB` textures + `80.4 MB` buffers + `28.1 MB` 4× MSAA renderbuffers = `300.2 MB`); the remaining GPU footprint (`591 MB`: `361 MB` unmapped Metal/driver + `165 MB` GPU `tag 14` + `56 MB` VM/IOSurface) is dominated by ANGLE/Metal state and `203` pre-compiled shader programs, while Tab (`526 MB`) is dominated by WASM linear memory (~200 MB incl. `92.0 MB` `index.pck` in MEMFS), Chrome/Blink `tag 14` (`168 MB`), and V8 JS heap (`117.3 MB`).

### The first 300 m of town, assembled · 28 December 2026
- A part of the streets (`Part` in `sm_streets.gd`) whose files are not whole rests and is fetched again (`_fail`, `resting`); it never counts as `whole()` meanwhile.
- The houses are solid: `_put_homes()` hands the town's ground to `homes.begin()`. A new parcel of houses has to do the same, and once only: `_walled` says that the ground knows this part already.
- `feat/the-town`: `feat/dewey` at `930481ab` (66 houses under roofs out of the laser survey, gardens, the level Incline) and `feat/one-trip` at `957fc96b` (no hitch when the car starts to drive itself), with Atum World `feat/the-town` (its #104). The check in Chrome looks at the houses along the road and to its sides at 250 and 500 m (`town-*.png`).
- The check stops the car at the highway before it gets out: the car now arrives there by itself and drives on.
- Page `v-b7ce1a9f03d1`: 41 and 31 checks, 686 programs, 70 MB before one can play. In the pictures the car that drives itself took the wrong way out of the drive; mended in Atum World `420142ad` (`traffic.gd`, `network.quickest`). Look at `dewey-drive-*.png` in each round: the car has to turn left out of the drive.

### The houses from 420 to 850 m, a parcel of their own · 28 December 2026
- `sm_homes_2` comes from 400 m on and goes at 440 m. In Chrome on the M2 mini at 25 mph: at most 33 ms in a frame while it is fetched from the same machine and built within 2 m of the way, 24 MB of meshes, 94 draws more at metre 620, 4 MB to fetch (gzip). Tab and graphics together some 65 MB more at metre 780.
- The small roofs over the doors were signal red, their colour two places too early in the file. Mended in Atum World `43d5b8d3` with a test, and in both parcels.
- `tests/streets_solid.gd` had not known a parcel without parked cars and hung. Both ways and the way to the sea are driven without touching any of the 102,861 walls.

### After the review of 420 to 850 m · 28 December 2026
- Two alleys were closed to cars by the measured houses. The houses were right and the map was not: 247 of them stand 0.73 m east and 0.81 m south of their outlines in OpenStreetMap, and the asphalt of the alleys lies as far beside its lines. `frame` and `roads` in `sources/streets/sm/changes.json` move the outlines, 28 alleys and yards and the plain houses. Hill Place North has 3.35 m between houses (2.67 with the map's houses, 1.18 with the measured ones), the alley south of it 3.20 (2.77, 1.04). The build of a town now refuses drawn houses that take a lane its room, and all six stretches as far as Bubuey's pass.
- The bays are part of the outlines: the ground below them is solid. A house that stands at the pavement has none, and no porch.
- Each wall is told once, by the town: `sm_homes` holds 1 wall instead of 749, `sm_homes_2` 4 instead of 2,108. `python3 tests/homes_once.py ATUM` checks it.
- 143 houses instead of 160 are drawn anew: of the others the laser saw less than 45 % of the outline, or a sliver beside a larger building. They stand in `sm_houses` as before.
- Drives and paths are checked against hedges as wide as they are drawn, the slabs over the strip at the kerb too. Atum World `8e2b1a28`.
- Page `v-256b893de453`, on the owner's link: 43 and 31 checks, 684 programs, 71.4 MB before one can play, Dewey Street at most 50 ms a frame. Measure long frames only while nothing else runs on the machine: beside other jobs the same page showed 483 ms at 43 m.

### After the second review: what stood beside the alleys · 28 December 2026
- Trees, poles and shrubs had been set by the asphalt before the alleys moved, and some stood in the way of a car then. Everything solid is set by the lanes now (`Beside` in `sources/streets/sm/kerb.py`), and every lane and turn of the town, 5,576, is measured against all that stops a car in the running game (`tests/solids.gd`, `tests/envelope.py`): on none does a car get nearer to a tree, post, hedge, garden wall or parked car than on `main` of the day before, and it touches something on 115 instead of 147. The alley at (196, -218) has 1.23 m beside the middle of a car again (0.14 after the move, 1.22 before it), Hill Place North 1.61 (0.53, 1.61). One passage of 10 cm between two walls, (11, -393), where no car fits, lost 3 cm more to its house. What is left are cars parked in a lane, which close it for traffic, gates that the laser saw as walls, and ways between houses too narrow for a car.
- The build of the town knows what stands in it (`solid.npz`, `stands` in `rules.json`) and ends with an error that names tree and lane if one has less room than before. Stretches 3 to 6 get that with it.
- 19 drives and ways through car parks go along with the houses beside them. Two of them had led through a wall that they ran beside; now each crosses the houses that the map lets it cross, and no other. Too narrow for a car they were and are.
- Plain houses are compared part by part with the drawn ones: 6 lost a wing that stood in one. A wall that begins in a house and goes on in the garden is told from the house on. What an older `homes.py` told is not taken any more. Atum World `e0fef0f8`.
- Assembled in `feat/the-town-2` with Atum World `5e5e269b`.
- Page `v-28d7e55dd0f0`, on both links: 43 and 31 checks, Dewey Street at most 67 ms a frame, 72 MB before one can play.

### Web memory Step 1 (evaluated & dropped) + Step 2 CPU/WASM peaks (`cd2a8e93`) · 28 December 2026
- **Step 1 startup-parceling (dropped)**: moving `sm/`, `sounds.bin`, `sm_plants`, `sm_homes`, `sm_houses`, `sm_street`, `sm_dewey` outside, `model_y`, and `players/{pf,pm}` out of `index.pck` (`120 → 29 MB`, `firstWire 64.43 MB`) saved only `70 MB` at End (`2,066 → 1,996 MB`, below the `~80 MB` threshold), regressed Room (`+18 MB`) and Bubuey's (`+52 MB`), slowed boot `+1.0 s`, and added hitches (`66.7 ms` Dewey, `550 ms` forecourt). Dropped startup-parceling; kept only chunked 1 MiB `Later.bring()` with `courier.release()`, immediate `BUBUEYS_PARCELS` drop, and omitting unused `sm/buildings.json` (`firstWire 70.43 → 70.34 MB`, `0` parts before play).
- **Step 2 shader-program splitting (skipped)**: on the 686-program page, early-only (`progs=431`, `77` misses) cost `+24 MB` (`1,577 → 1,601 MB`) and empty (`progs=254`) cost `+74 MB` (`1,651 MB`) from live synchronous ANGLE/Metal compiles.
- **Step 2 CPU copies & WASM parsing peaks (kept, zero visual change)**: streaming `.glb.bin` buffers (`glb_meshes.gd`), uncached unique `cabin.glb.bin` (`car.gd`), zero-copy `growth.gd`, immediate `slope.y` / `_walls` / `_net_ref` / player-parse cleanup, `Ground.warm()` + `Scanned.put_texture()` / `release_raw_names()`, and `Stretch.Reader.begin(..., consume_staged=true)`. Cuts permanent WASM linear memory peak by **`-39.7 MB` at Bubuey's (`238.5 → 198.8 MB`)** and **`-57.2 MB` across the full 17/17 story (`343.5 → 286.3 MB`)**; `story_browser_check.mjs` passes **43/43 (`story`, `1,032 + 937 = 1,969 MB`, `-47 MB`)** and **31/31 (`road`, `927 + 939 = 1,866 MB`, `-101 MB`)** with `0` errors and `0` Dewey frames `> 50 ms`.

### Astra review fixes (`a–h`, Atum World `6a1c14f5`) · 28 December 2026
- Fixed all 8 review faults from `cd2a8e93` / `9d6a660c` (each verified RED before fixing): removed pre-start trimming (`trim_heavy`, `_trim_town_for_travel`) so failed travel leaves the current road/town whole and marks failed destinations unready; checked `_preloaded_tex` before disk in `Stretch.Reader` floor-only and full-plants paths so staged Highway 1 stretches keep `below` (forest floor); added `.pck` directory inspection, multi-caller waiter lists, drop tracking across all proofs (desktop-safe), and immediate temp `.pck` cleanup (`1`, `1 MiB`, `1 MiB + 1`, `2 MiB - 55` chunk tests) in `Later`; copied `plan.slope` in `Footing`; passed `net` to `town.set_network(net)` in `Stretch.take()` and retained `_preloaded_net` in `Town.network()` until `close()`; accepted optional `land_bytes` (or cleanly refused `{}`) in `Town.read_from_bytes()`.

### The memory batch and the houses together · 28 December 2026
- A place that is left is freed at once (`_leave()` in `shell.gd`; until 29 December it only left the tree at once, and plants that were still being laid asked for their place, one error in Chrome on a sharp screen, `tests/pull_in.gd`). Its plants grow on other threads until then, and since the memory batch the town's ground is given back in the same moment: they asked an empty ground, 564 errors in `tests/story.gd` in a build with threads. The page has none and was not touched by it.
- Measured: 2,001 MB after the story (2,048), 1,901 on Highway 1 (1,992); 43 and 31 checks.

### Travel-overlap verification, Part B baseline attribution, and Part A texture compression (`feat/textures-smaller`, Atum World `a956d95c`) · 28 December 2026
- **Travel-overlap measurement (`31934275` vs `61e492ea`, `dpr=1`, all 6 runs `err=0`)**:
  - Highway 1 (`bixby`) → Fort Point (`sf`): peak `1,158 + 997 = 2,135 MB` (WASM `343.5/264.7`) → `1,087 + 1,008 = 2,066 MB` (WASM `286.3/233.7`), delta **`-69 MB` footprint / `-57.2 MB` WASM alloc**.
  - Santa Monica (`sm`) → Bush Street (`sf_bush`): peak `860 + 921 = 1,772 MB` (WASM `286.3/240.5`) → `861 + 915 = 1,774 MB` (WASM `286.3/257.1`), delta **`+2 MB` footprint / `0.0 MB` WASM alloc**.
  - Distant Highway 1 stretches (`plaskett` → `bixby`): peak `1,028 + 1,010 = 2,038 MB` (WASM `343.5/269.8`) → `963 + 1,011 = 1,974 MB` (WASM `286.3/242.6`), delta **`-64 MB` footprint / `-57.2 MB` WASM alloc**.
  - Result: no `> 40 MB` overlap regression; kept clean destination-first unmount without adding validate-then-evict complexity.
  - **Highway 1 forest-floor check (`31934275` vs `61e492ea`, P1 b)**: `09_bixby_forest` `mean 0.179 / p99 1`, `10_little_sur_forest` `mean 0.207 / p99 1`, `11_point_sur_forest` `mean 0.180 / p99 1` (only animated surf foam moves by 1–2 frames; forest floor intact).
- **Part B — Fixed ~1.55 GB (`dpr=1`) / ~1.77 GB (`dpr=2`) baseline attribution (`footprint -p`)**:
  - **Empty Godot 4.7 web page (`0` extra programs, `19` built-in)**: `dpr=1` (`1280×720`) `268 + 158 = 426 MB`; `dpr=2` (`2560×1440`) `271 + 434 = 705 MB` (**`+279 MB`** purely from `2560×1440` canvas/IOSurface/MSAA backing).
  - **Shader program scaling (`0 / 150 / 300 / 450 / 664` of `story_programs.json.xz`)**: `426 / 497 / 598 / 674 / 758 MB` at `dpr=1` (`705 → 1,035 MB` at `dpr=2`) — **`0.500 MB/program`** (**`0.414 MB/prog`** GPU `tag 14` ANGLE/Metal + **`0.086 MB/prog`** Tab `tag 14` client state). Breakdown of the `664` programs (`39` shaders; `501` active at `dpr=1`, `551` at `dpr=2`): `builtin:StandardMaterial3D` `220` (`33.1%`), `MODE_RENDER_DEPTH` `226` (`34.0%`), `USE_ADDITIVE_LIGHTING` `207` (`31.2%`), `DISABLE_FOG` `352` (`53.0%`).
  - **Story page (`61e492ea`) isolated toggles (Room, `dpr=1` `690 + 860 = 1,550 MB` / `dpr=2` `689 + 1,081 = 1,770 MB`)**:
    - Directional shadow `2048 → 1024`: **`-6.0 MB`** exact (`glTex` & `OwnGfx`, `8.0 → 2.0 MB`); positional shadow atlas `4096 → 2048`: **`0.0 MB`** in Room (unallocated).
    - `MSAA 4× → 2×`: **`-33 MB`** GPU at `dpr=1` (`OwnGfx -16 MB`, `glRb -14.1 MB`); `OwnGfx -23 MB` (`glRb -21.1 MB`) at `dpr=2`. `MSAA 4× → off`: **`-62 MB`** GPU at `dpr=1` (`OwnGfx -33 MB`, `glRb -28.1 MB`); `OwnGfx -47 MB` (`glRb -42.2 MB`) at `dpr=2`.
    - `scaling_3d/scale=0.5`: **`-47 MB`** GPU at `dpr=1` (`OwnGfx -22 MB`); `0 MB` at `dpr=2` (`Panel.fit()` already applies `0.5`).
    - Halving WebGL canvas (`1280×720 → 640×360` at `dpr=1`, `2560×1440 → 1280×720` at `dpr=2`): **`-108 MB`** GPU at `dpr=1`, **`-251 MB`** GPU at `dpr=2` (`OwnGfx -149 MB`, `IOSurface -62 MB`).
  - **Tab `690 MB` split (`dpr=1` Room)**: `151.7 MB` WASM committed (`198.8 MB` alloc; `+130.6 MB` over empty Godot), `114.2 MB` `index.pck` in JS MEMFS (`83.9 MB` `.bin`, `17.9 MB` `.ctex`, `6.3 MB` `.json`, `4.0 MB` `.scn`), `~171 MB` V8 JS/WASM JIT/Blink base, `213 MB` Chrome C++/WebGL client `tag 14` (`113 MB` base + `~100 MB` story), `34 MB` WebGL transfer ring, `~6 MB` misc.
- **Part A — Opt-in `--texture-format {raw,bptc,s3tc}` (default `raw`, zero default visual change)**:
  - Audited all **111** uncompressed `>= 1 MB` textures (`411.5 MB` raw VRAM, `21.76 MB` Brotli-9 wire; `0` embedded GLB textures `>= 1 MB`): BC7 `102.9 MB` VRAM (`-308.6 MB`, wire `+30.04 MB`, first-DL `+9.46 MB`); S3TC `82.0 MB` VRAM (`-329.6 MB`, wire `+2.23 MB`, first-DL `-0.60 MB`); 9 baked lightmaps in BC7 `89.0 → 22.2 MB` VRAM (`-66.8 MB`), smaller wire (`7.02 → 6.03 MB`), `6–13×` lower error than S3TC or Half-Raw; Hybrid (9 lightmaps BC7 + 102 S3TC) `84.0 MB` VRAM (`-327.6 MB`), first-DL wire `-0.11 MB` (stays `< 70 MB`).
  - Engine `a956d95c` adds no-mipmap ATEX lightmap support in `Furnished._page()` and `pictures_pack.gd`; `sf_golden_gate.gd` `_picture()` uses `Pictures.load_texture(path, false)`; `sm_dewey_block.gd` decompresses `shade.png` before CPU `resize()`/`get_pixelv()`.
  - Desktop browsers (`Chrome 93+`, `Safari 16+` macOS, `Firefox 68+`) support `EXT_texture_compression_bptc` on Apple Silicon / DX11+ GPUs; iOS/Android mobile GPUs withhold it and Godot 4.7 WebGL2 (`drivers/gles3/storage/texture_storage.cpp:987`) software-decompresses automatically inside WASM with zero extra download (verified live with `EXT_texture_compression_bptc` hidden: `ready=true` in `5.01 s`, `compressedBptcCalls=0`, `0` WebGL/JS errors).
  - **Live RAW vs BC7 (`--texture-format bptc`) 3-point footprint (`footprint -p`)**:
    - `dpr=1`: Room `1,530 → 1,402 MB` (`-128 MB`, GPU `-111 MB`, `glTex 187.7 → 104.3 MB`); Bubuey's `1,908 → 1,741 MB` (`-167 MB`, GPU `-174 MB`, `glTex 241.2 → 113.3 MB`); End `17/17` `2,029 → 1,883 MB` (`-146 MB`, GPU `-106 MB`, `glTex 139.3 → 70.0 MB`, WASM `343.5 → 286.3 MB`). `index.pck` `raw 114.21 → 134.84 MB`, `br9 59.29 → 68.06 MB` (`+8.77 MB`, `firstWire 70.31 → 79.62 MB`).
    - `dpr=2`: Room `1,743 → 1,676 MB` (`-67 MB`, `glTex 222.5 → 135.0 MB`); Bubuey's `2,207 → 1,897 MB` (`-310 MB`, GPU `-266 MB`, `glTex 276.4 → 148.5 MB`); End `17/17` `2,269 → 2,253 MB` (GPU `-102 MB`, `glTex 174.5 → 105.2 MB`).
  - Full-size PNG pairs (11 views: 8 venues + 3 Hwy 1), 200% worst-patch crop sheets (`crops_raw_vs_bc7_200pct.png`, `crops_hwy1_31934275_vs_61e492ea_200pct.png`), `texture_table.md`, and `part_b_breakdown.md` saved in `~/Wanderlust-native/work/neon/textures_compare/`.

### Step A deferrals, WASM heap step (`heap.mjs`), and approved BC7 textures (`feat/textures-smaller`, Atum World `3cfb28cb`) · 28 December 2026
- **WASM heap step (`tools/play/web/heap.mjs`, Atum World `1b435a95`)**: narrows `_emscripten_resize_heap` in `index.js` from `+20%` (up to `+96 MiB`) to `~4%`, min `8 MiB`, max `16 MiB` (hard-failing the build unless matched once). Before vs After on the same page: `grow()` `12` calls (`max 18.1 ms`, `sum 19.2 ms`) → `26` calls (`max 4.0 ms`, `p95 3.8 ms`, `sum 11.5 ms`); Highway 1 `plaskett` WASM `286.3 → 253.2 MB` (`-33.1 MB`), End `dpr=2` `343.5 → 299.3 MB` (`-44.2 MB`).
- **Step A post-curtain deferrals (`413b5d2f`, Atum World `3cfb28cb`)**: split `sounds/everyday/sounds.bin` into 90 per-clip QOA files (`Bank.open_later()`), moved unchosen traveller `players/pm`, all remaining `sm_bubueys` files, `sm_plants` (incremental `Thicket.begin_bits()`), `sm_houses`/`sm_street >= 400 m` (`_mid`), and far-only parked cars (`defender_110`, `porsche_930`, `vw_t1`, `>= 635 m`) into `parts/` fetched only after the curtain opens and dropped via `Later.drop_pack()`. `sm_homes` untouched (read-only analysis: `10.42 MB` geom across 36 meshes; `8/36 = 1.77 MB` `< 150 m`, `28/36 = 8.65 MB` `>= 150 m`). Step A RAW cut `index.pck` `114.21 → 77.05 MiB` raw (`59.29 → 39.59 MiB` br9) with `0` visual change (`02_dewey_forecourt.png` `mean 0.001, p99 0, max 3`).
- **Approved BC7 policy (`--texture-format bptc` default, `--texture-format raw` opt-out, no S3TC for story textures)**: all 9 baked lightmaps stay RAW; all deferred part `>= 1 MB` textures and all 5 first-download non-lightmap groups use BC7.
- **Combined `footprint -p` (`61e492ea` → Step A + `heap.mjs` + BC7, `0` errors, `deweyFrames max 16.8 ms / 0 over 50 ms` at `dpr=1` and `dpr=2`)**:
  - `firstWire`: **`70.31 → 55.85 MB`** (`0` parts before curtain; `index.pck` `87.21 MiB raw / 45.54 MiB br9`); ready `4.40 → 4.02 s` (`dpr=1`), `4.78 → 3.79 s` (`dpr=2`).
  - `dpr=1`: Room `1,530 → 1,458 MB` (`-72 MB`), Bubuey's `1,908 → 1,795 MB` (`-113 MB`), End `2,029 → 1,934 MB` (`-95 MB`, WASM `343.5 → 277.9 MB`).
  - `dpr=2`: Room `1,743 → 1,680 MB` (`-63 MB`), Bubuey's `2,207 → 2,003 MB` (`-204 MB`), End `2,269 → 2,144 MB` (`-125 MB`, WASM `343.5 → 299.3 MB`).

### Merged `origin/feat/lighter` (`da310a3e`, Atum World `257baa32`) onto `feat/textures-smaller` · 28 December 2026
- Merged `origin/feat/lighter` (`da310a3e` / Atum World `6c098fa8`) onto `feat/textures-smaller`, hardening `Thicket.begin_bits()` for synchronous tree-exit (`_exited`/`_gen`/`failed`), aligning `"_mid"` and `sm_plants` with `Part._fail()`/backoff/half-built-drop resilience, and keeping shared `sm_parked.pck` mounted across Santa Monica street parts and dropped on leaving town.
- Headless: engine `page.mjs`, `circles.py`, `anka_browser.gd`, `sh tests/run.sh country` (`193 s`, `0` skips); game `engine.py`, `story_parcels.py`, `homes_once.py`, `story_defer.gd` (29), `story.gd` (175), `saves.gd` (58), `trip.gd` (53), `traveller.gd`, `start.gd`, `fort_point.gd`, `sf_hotel.gd`, `road_charger.gd` (7), `pull_in.gd` (22), `streets_solid.gd` (100,213 walls) all PASS.
- Chrome (BC7 default, `firstWire 56.42 MB` [base `56.42` + parts `0`], `deweyFrames max 16.8 ms / 0 over 50 ms`): `story_browser_check --mode story` **43/43 PASS, `0` errors, `1,002 + 883 = 1,885 MB`** (`-116 MB` vs `feat/lighter` `2,001 MB`); `--mode road` **31/31 PASS, `0` errors, `875 + 938 = 1,813 MB`** (`-88 MB` vs `feat/lighter` `1,901 MB`); `footprint_bench`: `dpr=1` Room `1,593` / Bubuey's `1,853` / End `1,968 MB`; `dpr=2` Room `1,721` / Bubuey's `2,073` / End `2,168 MB`; `check_step_a_extras` PASS (`0` errors).

### The houses from 850 to 1,280 m · 28 December 2026
- `sm_homes_3`, a parcel of its own like the one before. 430 m of the way, 122 houses in place of the plain ones, 4.3 MB to fetch (gzip; 2.8 with brotli). At most 37 draws more than before, at 960 m (462 to 499). At 25 mph from 800 to 1,300 m in Chrome on the mini, twice, while the parcels of two stretches arrive: half the frames within 16.7 ms, 95 of 100 within 18.4, the longest 24. The parcels came from the same machine; over a real line they arrive later, not slower.
- Measured: outlines, heights, roofs, street trees. Inferred: 18 of the court's 41 houses, the kind of each house. Invented: windows, doors, wall colours, gardens; the photograph from the air shows roofs and no walls. [Three places on the stretch](../places/bixby/docs/streets_850.webp), from the driver's seat and from behind the car, beside the aerial photograph and the laser heights.
- An estate has one builder and one painter: `planes.estates()` finds a court of some forty small bungalows north of the way by their width, roofs and gaps, and all of them get one paint. Plane trees had torn some of their roofs in the laser survey and made one of two others; these stand on their outlines of the map, under the roof that their fellows have (`planes.hipped()`).
- The far sections of the town carry the colours of their ground and their gardens themselves (`tools/streets/carry.py`): 1.77 MB less in the first download, and what a stretch adds to the gardens no longer goes there.
- Plain houses with a shadow up to 60 m instead of 45 were to save a second draw of every shape. At six places it changed 0, 0, -3, +8, +28 and 0 draws of some 400. It stays at 45.
- `story_browser_check.mjs --on SSH_HOST --url PAGE` plays the check on another Mac, in a hidden Chrome with a temporary profile, over SSH. The page has to be served there. It asks that Mac for the memory, and leaves nothing behind. Without `--shots` it takes no pictures; each stops the page for about 0.9 s on a sharp screen.
- A fresh profile is not a first visit: macOS keeps the Metal pipelines of Chrome outside it (`com.google.Chrome.helper/com.apple.metal` in the user's cache folder, also used by the owner's Chrome, so it stays). The first run on a Mac had 33 to 50 ms on Dewey Street and 28 stops over 100 ms, the third 16.7 and 4.

### Shops, offices and houses from 1,280 to 1,710 m · 28 December 2026
- Checked in the page with the lighter start: 43 and 31 checks, 728 programs, 55 MB before one can play.
- The same page on the owner's MacBook Air M2 at its sharp screen, first visit of this version (most shaders known from the one before): story 16.7 ms everywhere in the median, 11 stops over 100 ms, worst 733; footprint 2,563 MB after the story, 2,857 at the crossing to Bixby, where the longest frame is 250 ms.
- `sm_homes_4`: 430 m of the way, 22 houses, 0.7 MB to fetch (gzip; 0.5 with brotli). Large buildings line this stretch, so few of them are homes. The gardens add 0.15 MB, which travel with the far sections; `sm_houses` is 0.07 MB smaller than it was, the name boards included. The first download stays as it is.
- 61 shops, offices, halls and large flats of the whole town stand as one block each, on their outline and under one roof (`sources/streets/sm/blocks.py`, ATUM `tools/houses/dress.py`), with fronts by rule and twelve invented names. They had been cut into boxes two metres wide, on whose walls hardly a window fitted.
- Draws: at most 47 more than before, at 1,600 m (516 to 563). At 25 mph from 1,230 to 1,730 m in Chrome on the mini: half the frames within 16.7 ms, 95 of 100 within 18.4. While parcels 2, 3 and 4 arrive at once: 49.6 ms at the longest, measured from 790 m, where houses have been in view. The other drives had single frames of 75 to 260 ms, each at another place, while other work ran on the machine; the last one had none over 19.
- Where no house has been in view yet, the first one costs a frame of 220 to 340 ms: the browser makes its shaders then. The page that was measured has an older list of what to make ahead (`programs.json`). That of the story has to be recorded with these houses and fronts, or a saved game that goes on here has that frame.
- Measured: outlines, heights, ground, roofs, street trees. Inferred: which walls look at a street, that the large building between two offices belongs to them, the kind of each house. Invented: all windows, doors, names, awnings, paint and parapets. [Three places on the stretch](../places/bixby/docs/streets_1280.webp).

### Codex Astra P1–P2 fixes (`a`–`f`) and `feat/the-town-3` merge (`feat/textures-smaller`, Atum World `b5f59c6c`) · 28 December 2026
- Resolved all 6 review findings on `e8f56dfe` / `257baa32` (RED-first tests in `tests/story_defer.gd` [38 checks] and `tests/story_parcels.py`): (a) preserve saved `pm` identity on offline/corrupt restore with background retry and truthful `8` handling; (b) mount `sm_parked.pck` at disjoint `res://assets/cars/sm_parked` with multi-shelf `LotCars.car_dir()`; (c) town-owned `sm_parked` request/cancel in `sm_streets.gd`; (d) `StagingFooting` atomic commit after all `Part` steps succeed; (e) `sm_bubueys.gd` wear texture cache + late VW rebuild and `story.gd` `sm_parked` bring; (f) `Bank`/`Voices` `150 ms` deferred one-shot replay + `Heard` car/café prefetch.
- Merged `origin/main` (`c1ca2c73`, `sm_homes_3` + `tools/streets/carry.py` / Atum World `771eb1c1` → `b5f59c6c`).
- Verification: Atum World `sh tests/run.sh country` (`249 s`, `0` skips) and `streets` (`181 s`, `0` skips); all Wanderlust headless tests PASS (`story_defer.gd` 38, `story.gd` 175, `homes_once.py`, `streets_solid.gd` 104,414 walls); Chrome BC7 page (`bytesBeforeMove = 54.75 MB`, `0` parts before curtain, deleted after run): `--mode story` **43/43 PASS, `0` errors, `1,043 + 886 = 1,929 MB`**, `--mode road` **31/31 PASS, `0` errors**, `check_step_a_extras` PASS (`0` errors).

### The houses from 1,710 to 2,140 m · 29 December 2026
- `sm_homes_5`: 430 m of the way, 83 houses and blocks of flats in place of the plain ones, 3.8 MB to fetch (gzip). The gardens add 0.19 MB, which travel with the far sections. The first download gets no larger by this stretch.
- Draws: at most 85 more than before, at 1,750 m (552 to 637). It was 108 at first. Houses are drawn by squares of 64 m, and one with a single house costs as much as a full one; now a square with fewer than three goes with its neighbour. The five parcels had 86 squares and have 65. A drive whose square has no house had been drawn with another 170 m away, which was therefore always in view; it goes with the nearest now.
- At 25 mph in Chrome on the mini, from 1,280 to 2,160 m, twice: half the frames within 16.7 ms, 95 of 100 within 18.5, the longest 21. The parcel comes at 1,170 m, for the way bends: measured twice from 1,050 m, no frame over 19 ms while it arrives. One of these two drives had a single frame of 115 ms at 1,336 m, where nothing came or went; the other had none there.
- A building with two roofs that the laser tells apart stands as two blocks (`parted` in `blocks.py`). There are three in the town, none on this stretch: one behind the shops at 1,540 m, two beyond Bubuey's.
- `tests/homes_once.py` found two faults on this stretch. A lean-to in the light well of a block of flats had an outline of its own inside that of the flats (put right in ATUM `tools/houses/homes.py`). And a "house" that the map does not know was a corner of flats that stay plain, seen by the laser through a tree: such a one is no longer drawn (`corner` in `homes.py`; one in the five stretches).
- The town calls the drawn houses by their number, which follows the place of a house now and not the square it is drawn in, so that other squares do not change the town.
- Measured: outlines, courts, heights, ground, roofs, street trees. Inferred: the kind of each house. Invented: windows, balconies, doors, paint, gardens. No shop or office stands along these 430 m. [Three places on the stretch](../places/bixby/docs/streets_1710.webp).
- The whole story and Highway 1 played with it in Chrome on the mini: 43 + 31 checks, no error, 55 MB before one can play, 1,948 and 1,967 MB of memory. No new kind of surface, so the list of shaders stays as it was. The lanes were not measured again (`tests/envelope.py`); no lane was moved.
- On the MacBook (M2 Air, sharp screen, the published page, two visits one after the other). First visit to this version: Dewey Street 30 frames a second in the middle, longest stop 967 ms, 13 over 100 ms. Second visit: 60 nearly everywhere, longest 567 ms in the room, 5 over 100 ms. Memory 2,560 MB after the story, 2,372 on Highway 1.
- `story_browser_check.mjs` played from another Mac asked for the state over a line of 0.34 s and came too late for what is short (the first card, getting in through the door). The page now notes its own past (`window.__past`), and the check reads that. The notice that Highway 1 cannot be loaded came after 14.1 s there: files of the town, asked for before, arrived until 5.8 s after the jump, and the game gives a line 8 s (`NO_LINE`) from the last thing that came. The check measures from the last file now: under 12 s, and under 20 s in all.

### The houses from 2,140 to 2,560 m, and the whole way looked at · 29 December 2026
- `sm_homes_6`: 420 m of the way up to the motorway bridge, 63 houses, shops and blocks of flats in place of the plain ones, 2.4 MB to fetch (gzip). The gardens add 0.13 MB, which travel with the far sections. The first download gets no larger by this stretch. 433 houses are drawn in six parcels now.
- Draws: at most 31 more than before, at 2,350 m (426 to 457); at five of eleven places there are fewer.
- The whole way at 25 mph in Chrome on the mini, 0 to 3,400 m in three drives: half the frames within 16.7 ms, 95 of 100 within 18.5, none over 50. Driven twice: the longest frame was 23 ms the first time and 38 the second. An earlier drive had a single frame of 53 ms at 1,639 m, where nothing came or went.
- **Bubuey's is at 3,410 m, not at 2,560.** From the bridge on, about 60 houses are still plain, most of them between 2,600 and 2,800 m. That is a seventh stretch; its survey is fetched.
- A picture each 100 m found faults older than the houses. Put right:
  - At 2,250 m a strip of pavement with two kerbs lay across our lane on Pico Boulevard, at 848 m a finger of it reached into the corner of 23rd Street and Ocean Park Boulevard. Where the trace of one street ended before the next began, pavement was left between them. The traces run on into the crossing now, along the kerb in the photograph.
  - Six zebras were painted twice, one from each of two crossing streets, and gave a zigzag: at 848, 1,518 and 3,000 m, and three by Lincoln and Santa Monica Boulevard.
  - 33 grey boards stood alone on the pavement, one of them in sight of Bubuey's. The laser had seen something there that is no wall, perhaps a van, a cabinet or a clipped bush. What stands alone, is shorter than 5 m and higher than 1.2 m is no garden wall any more, neither drawn nor told to the cars (`garden_walls` in `kerb.py`). On the road to the sea 18 more go the same way.
- What is left: the plain houses beyond the bridge; bare halls without doors or signs from 3,100 m on; the motorway bridge without joints or railings; at 1,660 m a ledge of a house that sticks out of a tall hedge; one crossing on the road to the sea, Lincoln at Olympic Boulevard, where two zebras overlap by a third.
- Found, not yet put right: the 178 garden walls that are left along the road to the sea (`olympic`, `shore`) stop a car, but no file that is drawn has them.
- Bubuey's from nine places (yard, alley, both ways along the street, across it, from above): nothing stands twice, and no plain house is within 100 m. Over the hedge the upper floors of a few show, 110 to 125 m away; they belong to the seventh stretch.
- Measured: outlines, heights, ground, roofs, street trees, kerbs of the photograph. Inferred: the kind of each house, which walls of a shop look at a street. Invented: windows, doors, paint, gardens, the names of shops. [Three places on the stretch](../places/bixby/docs/streets_2140.webp).

### From the motorway bridge to Bubuey's, 2,560 to 3,410 m · 29 December 2026
- The original desktop review used Forward+. The Linux compatibility run checked the street at 2,650, 2,750, 3,000, 3,150 and 3,250 m, in daylight with shadows. Desktop GL overexposes sunlit plaster, and the rule-built commercial frontage still reads plainly. The screen and memory targets on the M2 Air remain open.
- `sm_homes_7`: 75 houses are drawn of 107 measured, 36 of them mobile homes, 2.0 MB to fetch (gzip). At most 33 draws more than before at the places counted (limit 100).
- The halls from 3,100 m on have fronts by rule: workshops, studios, stores (`halls()` in `styles.py`). Windows, doors, gates and paint are invented; outline and height are measured.
- The motorway bridge at 2,565 m: joints over the columns and at both ends, the wall laid in lengths on a foot of concrete. The laser shows no railing, only the wall. The joints are inferred from how the state builds, and need a matching view from below.
- Hedges end half a metre from a house (`beside_homes` in `plants.py`), so no ledge sticks out at 1,660 m. Lincoln at Olympic Boulevard: the false zebra is out, a missing one is in, from the photograph.
- 178 garden walls by the road to the sea stopped a car and were not drawn. 78 bound a yard and are drawn, the others stop nobody (`on_yards` in `kerb.py`).
- 28th Street is up to 0.8 m wider between some 1,560 and 1,850 m, by the laser. Of 250 parked cars 7 still stand partly on the cycle lane; it was 28.
- The per-position choice of parked models made two cars too long for five lanes and turns. `street.fit_parked` checks the full box of each model against Atum World's lane envelopes, takes a shorter model from the same class only where clearance fell, then asks `Beside.park` for the kerb position. The shore car moved 20 cm. A surveyed model stays fixed. `tests/parked.py` puts both longer cars back to prove the repair. `solid.py` found no loss across 109,968 walls with all 45 existing allowances unchanged.
- Other kerbs may lie up to a metre too near the road, mostly between 450 and 1,300 m, but that measure is rough (`workshop/sm-homes/kerbfit.py`). Not touched.


#### Road clearance after the house build

From `places/bixby`, with `ATUM` pointing to the engine checkout and the source dependencies installed, run:

```sh
python3 tests/parked.py "$ATUM"
godot --headless --path game --script ../tests/streets_solid.gd -- way
godot --headless --path game --script ../tests/solids.gd -- /tmp/sm-solids.bin
python3 tests/envelope.py "$ATUM" /tmp/sm-solids.bin
```

With the final parked-car choices, both directions pass against 129,220 active walls. The build and runtime agree on all 109,968 walls within two metres of a car. Across 5,576 lanes and turns none has less room than the baseline, which already allowed 45 tight cases. No clearance allowance was added. Atum World supplies the obstruction query. The surveyed kerbs, cars and alternatives belong to this town.

### First-visit Metal pipeline measurement (`--cold`, `feat/programs-and-screens`) · 29 December 2026
- Added `--cold` (and `--cold-seed N`) plus per-phase `MTLCompilerService` CPU tracking (`mtlCompilerCpuSec`, `mtlPhases`) to `places/bixby/tools/story_browser_check.mjs` without touching `com.apple.metal`: wraps `WebGL2RenderingContext.prototype.shaderSource` before `ahead.js`/`renderer.js` so `ahead.js` matching sees original sources (`aheadBefore.missed = 0`, `0` WebGL/shader errors) while salting 100% of rasterized VS (`455/455`) and color FS (`467/467`) shaders with a per-run nonce behind an unreachable `gl_Position.w < -1.0e35` / `gl_FragCoord.w < -1.0e35` guard (zero pixel change, zero `discard`).
- Proved on published `v-e8df29f6392c` (`dpr=1`): warm `ready 4.79 s`, `0.00 s` `MTLCompilerService` CPU, `7` post-boot frames `> 100 ms` (worst `600 ms`, Dewey `0 > 100 ms` / worst `67 ms`); `--cold` #1 & #2: `ready 13.41 / 11.47 s`, **`113.35 / 99.39 s` `MTLCompilerService` CPU**, `15 / 18` post-boot frames `> 100 ms` (`room_forecourt` `8–9 > 100 ms`, worst `1,117–1,400 ms`; `Dewey 40 m` `2 > 100 ms`, worst `1,267–1,433 ms`; `Bush Street` `1,183 / 617 ms` behind curtain).
- Cold pipeline probe (`seed 106609`, `83.29 s` CPU): `ahead.js` compiles `MTLLibrary` (`~0.15–0.20 s` CPU/program; `~120 ms/program` if `LINK_STATUS` blocks synchronously) but not `MTLRenderPipelineState`, which compiles in Chrome's GPU process on first draw per `(program, FBO, VAO, state, mode)` (`249` unique pipelines across `159` drawn programs = `1.57×`). During `dewey_drive`, `ahead.js` linked `0` programs (`aheadLinks = 0, godotLinks = 0`), yet `34` new Metal pipelines (`20` pre-linked programs) burned `1.57 s` CPU and caused a `1,283 ms` GPU-process stall (`67 ms` warm); behind `bush_curtain`, `29` new pipelines compiled behind the curtain and `bush_post` had `0` new pipelines, `0.00 s` CPU, and `17 ms` flat. Two proposals submitted to lead before building any fix beyond `--cold`.

### Proposal 1: Pre-warmed render pipelines, throttled open-play compilation, and reload preference (`feat/programs-and-screens`, Atum World `6a2a1692`) · 29 December 2026
- Pinned Atum World `6a2a1692`: `ahead.js` records per-program `(FBO, VAO, render state, mode)` pipeline tuples and pre-warms them via 0-pixel scissor degenerate draws behind curtains with full GL state preservation, quiet skipping of unsupported formats/attributes, `fenceSync`-paced batching, a `4 s` boot budget cap, open-play throttling (`LATER = 2`, pausing when `rAF > 22 ms`), `progress(names)`, and `prefer(name)` for mid-trip reloads; `ahead.gd` and `curtain.gd` expose progress and `show_progress()`.
- `story.gd`: splits Santa Monica into `drive` (`<= 350 m` from Dewey origin) vs `town` (`> 350 m`, requested in background once seated or `> 80 m` from origin), shows curtain progress when `wait_curtain` exceeds `2 s`, and saves `ahead.prefer(journey.active_scene)` on `_save_now()`. Verified headless: Atum World `page.mjs`, `circles.py`, `anka_browser.gd`; Wanderlust `engine.py`, `story_defer.gd` (38), `fort_point.gd`, `story.gd` (175).

### Proposal 2a: Keep emission enabled on Bush Street lamps/windows (`feat/programs-and-screens`) · 29 December 2026
- `sf_golden_gate.gd`: keeps `emission_enabled = true` on `_bulb` and `_lit` and toggles `emission_energy_multiplier` (`3.0`/`1.25` vs `0.0`) instead of switching `emission_enabled` at runtime (zero pixel change; verified `tests/sf_hotel.gd` OK). All audited `vertex_color_use_as_albedo` sites carry non-white vertex colors (`Label3D`, `sf_fort_point._paint`, `sf_golden_gate.laid`/`flat`, `sm_coast`, `kerbside/street`, `props`, `signals`, `suspension`), so none were altered.

### Proposal 2b: Gate daytime turn-signal `OmniLight3D`s and move dusk/night additive shaders to `evening` (`feat/programs-and-screens`, Atum World `0dfa00a6`) · 29 December 2026
- Pinned Atum World `0dfa00a6`: `vehicles/lights.gd` & `car.gd` add optional `glow_day` (default `true` so other games keep theirs); `glow_day = false` gates turn-signal `OmniLight3D`s (`glows`) to `night > 0.05` while keeping indicator lamps blinking identically (`tests/anka_car.gd` OK).
- `story.gd`: passes `"glow_day": false` in `_setup_car()`, and `_ahead_step()` records/prepares the `"evening"` occasion in the background whenever sun elevation `< 10°` (including saved trips opening in the evening) and drops it above `15°`. Audited all other places: outdoor lamps in `sm_dewey_block`, `sm_bubueys`, `sf_fort_point`, and `sf_golden_gate` are already off by day; indoor lamps in the Dewey room, Bubuey's, and Bush Street stay on as intended. `story_browser_check.mjs --record` captures a brief evening pass under `"evening"`.

### Proposal 2c: Bidirectional departed-place `ahead.over()` cleanup (`feat/programs-and-screens`) · 29 December 2026
- `story.gd`: `_ahead_step()` drops departed scene occasions in both directions (`sf_bush` drops `sf`/`big_sur`/`bubueys`/`town`; `big_sur` drops `sf_bush`/`bubueys`/`town`; `sm` drops `sf`/`sf_bush`) so unclaimed pre-compiled programs are freed on both forward and return trips.
- Claimed Godot programs (`BaseMaterial3D::shader_map` [204 progs] and `preload("...gdshader")` script constants [~340 progs]) are held by Godot's C++ caches and cannot be deleted from `ahead.js` without proxying all ~30 `gl.uniform*` hot-path functions to survive a return trip (skipped per "GO if it is small").

### Chrome verification of Proposal 1 + Proposal 2 (`feat/programs-and-screens`, Atum World `fa603752`) · 29 December 2026
- Freshly recorded `places/bixby/tools/story_programs.json.xz` (`779` programs, `123,828 B`, `1,006` pipelines across `447/779` drawn programs, `14` FBOs, `40` VAOs, `33` states; `dpr=1` daytime-only `499` vs `#117`'s `579` = `-80`, plus `48` exclusive `"evening"` programs = `547` total) after keeping `sf`/`sf_bush` separate from `"evening"` (`622ce11e`), honoring empty `drawBuffers([])` on depth-only scratch FBOs (`9840ab27`), and tuning warm boot batching + sampler save/restore (`fa603752`).
- **Cold twice (`--cold`, `dpr=1`)**: before (`v-e8df29f6392c`) failed `Opening cards closed` (`1` err) on both runs with `Dewey 40–44 m` at `1,267 / 1,433 ms` (`2 > 100 ms`), `room_forecourt` `8–9 > 100 ms` (worst `1,117 / 1,400 ms`), `Incline` `150–167 ms`, `MTLCompilerService` `31.14 / 31.20 s` in `room_forecourt` and `2.11 / 2.34 s` in `dewey_drive`; after passed **43/43 (`0` err)** on both cold runs with `ready 13.54 / 14.80 s` (`+0.13` to `+3.33 s`, within `+5 s`), `room_forecourt` `5–6 > 100 ms` (worst `550 / 583 ms`, matching warm; MTL CPU `4.67 / 5.72 s`, `-83%`), **`Dewey 40–44 m` `50 / 67 ms` (`0 > 100 ms`, `p95 16.8 ms`; MTL CPU `0.21 / 0.24 s`, `-90%`)**, **`Dewey 88–267 m` `17 ms` flat**, **`Incline 29–602 m` `17 ms` flat**, `Bush` post-curtain `17 ms` flat, footprint `1,960 / 1,952 MB` (`-29` to `-33 MB`).
- **Warm (`dpr=1`)**: `43/43 PASS, 0 err`, `ready 4.52 s` (`+0.39 s` vs `#117` `4.13 s`), `Dewey 40–258 m` **`17 ms` flat**, `Incline` **`17 ms` flat**, `opened again 8.5 s` (was `9.7 s`), footprint `1,029 + 935 = 1,964 MB` (`-42 MB` vs `#117` `2,006 MB`), `aheadBefore.missed = 0`. `--mode road` warm: **31/31 PASS, `0` err**, `max 16.8 ms`, post-reload `bixby` `854 + 930 = 1,784 MB` with `pipesAll = 443, pipesDone = 443` (`335 early + 108 big_sur`, proving `prefer('big_sur')`).
- **Pixel equality & 2c return trip**: static Bush Street views (`bush-bay/lobby/stairs/door/fire`) match `#117` with `p99 <= 3` and `0.00% > 5%`; static Dewey/Cafe/Gate views match with `p95 <= 4`. Return trip (`SM → big_sur → sf → sf_bush → SM → big_sur`): `0` errors, `del 0 → 65 → 90 → 186 → 265` (`GPU -51 MB` on `sf → sf_bush`). `com.apple.metal` untouched (`1,066.7 → 1,158.7 MiB` across the two `--cold` runs); temporary built page `p_c12` deleted.
- **Astra review engine fixes pinned (`f9e75b13`)**: F1 (`READ_FRAMEBUFFER` untouched + WebGL2 `getParameter` allowlist), F2/F3 (`drive` kept in standby, urgent `ask`/`drop` on `base_name`, multi-occasion `prefer`), F4 (adaptive steady-rAF throttle, bounded postponements, hidden-tab pause), F5 (`flush` after `fenceSync` + unsignaled fence timeout), F6 (batched GL state save/restore & `getError`), F7 (`atumSteady.once` for optional `programs.json`), F8 (transform-feedback guard + sampler uniform reset to `0`), F9 (per-pipeline density bitmask filter).
- **Astra review game fixes (`story.gd`, `tests/story_defer.gd`)**: F2 maps Santa Monica destinations to recorded occasions (`drive`, `town`, `bubueys`, never `sm`) and releases `drive` on departure; F3 derives restored occasions from restored hour + destination latitude (`_scene_occasions`) so evening saves on Dewey Street and Bush Street urgently prepare and wait for `"evening"` behind the curtain before the first picture.

### First visit and a return at dusk · 29 December 2026

Atum World #113 supersedes the four-second wait described above. After required links finish the next optional batch may start only within 180 ms. This is a scheduling budget between batches. A slow draw can take longer. Where the browser is already missing frames, background work still makes occasional progress. A return to a saved street can ask for planting before the tree worker starts, so the shared planting loader now waits for the models before filling the first stand.

The headless deferral test passed 48 checks, including failed transfers and retries. The browser harness saved a trip in IndexedDB and restored a bridge, the Dewey bedroom and the hotel at 20:30. It also exposed the invalid worker wait. The standalone planting test reproduced the wait, then passed after the fix. On the shared Linux software renderer, three paired starts of the earlier four-second version differed from the previous page by −15.9, +24.8 and −57.5 seconds. Those runs show too much variation to establish a startup gain. Measure fresh and returning visits on the target Mac after the final shader recording.
