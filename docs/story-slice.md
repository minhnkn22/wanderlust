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
