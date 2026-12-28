# Story Slice 1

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
