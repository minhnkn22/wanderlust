# play

Everything around a place: its pin, its tests, its pictures and its app. Python 3 only, Pillow for the pictures. A new place gets these through
`starter/new.py`. Each file explains itself with `--help` or in its first lines.

| File | Use |
| --- | --- |
| `engine.py` | Lives at the root of a place as a copy. `python3 engine.py update ENGINE SHA`, `python3 engine.py check [--engine ENGINE]` (fast commit check against `atum.lock.json`, `places.lock.json` and game code), and `python3 engine.py modules [--apply Web]` (used-module export list for Godot). See below |
| `lint.py` | `GODOT=... python3 lint.py [PROJECT]`: checks every GDScript of a project with Godot's `--check-only` and high-signal warnings, fast and without a window, skipping `addons/` in a game. See below |
| `draw.py` | `GODOT=... python3 draw.py --path game --script ... -- --pictures OUT`: draws pictures on Linux without a screen using Xvfb + Lavapipe software Vulkan, reports which card drew, refuses speed measurements on software rendering, and verifies written pictures with `verify_views.py`. Calls Godot directly on macOS. See below |
| `place.py` | Pins place packages into a game under `res://places/<id>/` (`places.lock.json`), fetches their `store.py` packs, checks integrity offline, and refuses edits, links or path escapes. See below |
| `store.py` | Packs large built data outside Git (`put`, `get`, `check`) with SHA-256 verification, immutable `<name>-<sha12>.tar.xz` archives, `--offline` cache reuse and `--mirror` (folder or `https://` address). See below |
| `try.py` | `sh tools/try.sh` in a place, for whoever has only a clone of it: fetches the engine, makes the place, plays it, brings what is new (`update`), shows it in a browser. After a pull it makes again what is old. See below |
| `check.py` | `GODOT=... python3 check.py tests/checks.json --together 4`, `--shard 1/3`, or `--resume DIR [--again]` (digest-cached evidence that skips unchanged passing steps, retries failures, and supports `"cmd"`, `"promises"`, `"leaves"`, `"watch"` and `"draw": true` rows) |
| `files.py` | `python3 files.py [--needs FILE ... | --check-set FILE ...]`: checks [docs/SINGLE_FILES.md](../../docs/SINGLE_FILES.md) and explicit single-file consumer sets against real GDScript `preload`/`load`/`extends`, shader `#include`, and Python imports |
| `checks/water.gd` | `{"name": "water", "passed": "^WATER OK"}` in `tests/checks.json`: does the water of the town lie open, or has a sheet of plain land under the streets covered it |
| `checks/stands.gd` | `{"name": "stands", "passed": "^STANDS OK"}`: do trees, lamps, tubs and whatever else a place sets down stand on ground, at its height, and not in a house or a pond |
| `verify_views.py` | `python3 verify_views.py views.json CAPTURES --require trees.drawn` |
| `compare_views.py` | `python3 compare_views.py BEFORE AFTER --sheet changed.png --expect pier`: how far each fixed view moved, and those that did side by side |
| `bar.py` | `python3 bar.py game build/views --sheet bar.jpg --photos mine.json --best FOLDER`: what is still measurably bare, and the views beside those of an earlier place and of the real street |
| `numbers.gd` | `sh tools/try.sh numbers`: how many pictures a second each view of `data/drive.json` gets on this computer, how long the slow ones take, and what is drawn. Added to `numbers.txt` each time |
| `cpu.gd` | `godot --headless --path game --script .../cpu.gd`: processor time of a frame in the same views, without a screen, where other work on the computer disturbs less. Linux only |
| `cost.gd` | `godot --path game --script .../cost.gd -- --only drive-day`: draws and triangles by view and part, and what the game holds in memory against a budget of 3,000 MB |
| `pack.gd` | `godot --headless --path game --script .../pack.gd`: packs pictures for the graphics card into `data/pictures`, a quarter of their memory. See below |
| `packed.py` | `python3 packed.py game`: whether that has been done and is still true, in a second. Leaves with 1 if not, for a script that starts the game |
| `package_mac.py` | `GODOT=... python3 package_mac.py game build/app --version 0.1.0`, or `--check Web --notices build/web/NOTICES.txt`. Godot packs scripts, scenes, imported files and JSON by itself. Anything else (including mounted place `.bin` files and `CREDITS.md`) must be in the preset's `include_filter`, and the tool names what is not. It refuses a game that would start with Godot's own picture, and says so when one wears Godot's icon. `NOTICES.txt` beside the app or web export holds every credit and licence of the game, its mounted places and Godot: pass both on together |
| `start_picture.gd` | `godot --headless --path game --script .../start_picture.gd [-- --name N --ground RRGGBB --ink RRGGBB]`: the name of the game on a plain ground, as `start.png`, for the seconds before its first frame. Without it the window stays empty and dark, 14 s on a Mac mini in *Veil*. Keeps a picture of the game's own |
| `godot_notice.gd` | What Godot and the libraries in it ask to be told, as text. `package_mac.py` runs it |
| `mac_display.gd` | Both settings that a sharp picture on a Retina screen needs. `package_mac.py` runs it |
| `stream/serve.mjs` | `GODOT=... node stream/serve.mjs GAME --share 75`: the game runs here and is played in a browser elsewhere. See below |

## From a clone to playing

`sh tools/try.sh` is one command for somebody who has never seen the place: an owner on their own computer, a tester. New places have it. An older one takes `starter/place/tools/try.sh` and writes a `try.json`; the head of `try.py` says what may stand in it.

- It asks for Godot, for a Python that has ready-made packages for the tools and for whatever the build `needs`, and says what to install if one is missing. Packages go into `build/venv`, so nothing on the computer changes.
- **After `git pull`** it compares what Git has in the places that the build is made `from`, in the pin and in `try.json` with what it last built from. If something is new, it throws away what Git ignores in `clean`, imports and builds again.
  A pull that only laid new files beside old ones had given a town with some streets of yesterday. Saved games lie elsewhere and stay.
- **Somebody's workshop is never touched**: the script only cleans where it fetched the engine itself, into `build/atum-world`. With ENGINE set, or a clone of your own beside the place, it builds what is missing and no more.
- **`browser`** starts `stream/serve.mjs` and prints both addresses, and the one line that Tailscale wants once.

- **`numbers` and `pictures`** go through the views of `game/data/drive.json`: what somebody sees who is shown round. A row has `at` and `look`, or `car` and `way` to sit at the wheel. Unlike `views.json` nothing is judged by it,
  so it may change with what one wants to show. The place needs `show_view(view)` in its `main.gd`, as the starter has it. A place that is older gets told so.

Made for Ocean Park, where the first start from a fresh clone had failed after 25 seconds, and tried there on Linux. Nobody has run it on a Mac yet. Windows has no `sh`: untried.

## Checks that every town can name

`check.py` looks for `tests/NAME.gd` in the place first and then for `checks/NAME.gd` here. Each says at its head which words it takes. In Ocean Park, a town of 5 square kilometres, `stands` takes 5 seconds and `water` 22.

- **`water`** knows a sheet by its shader: it asks `anka_lies()`, or `--sheet` names it. Without one it fails and says so, because a check that looks at nothing must not pass: leave it out where there is no sheet. It does not see whether the water is drawn.
- **`stands`** reads what `tools/finish` wrote, and lists of a place's own with `--set`. It looks at the middle of each thing. One in 2,000 may be wrong, so in a small town none.

## Packing pictures

Without it a place looks the same and the card holds three to four times as much of its scans, leaves, goods, terrain orthophotos and people: in Ocean Park 1,085 MB in all in place of 750; in a standalone test game mounting California packages, 733 to 869 MB in place of 225 to 270. It must run

- once after cloning or making a place, since `data/pictures` and local `.import` sidecars are built and lie in no repository,
- before an export, which takes `data/pictures` and `.godot/imported/` along,
- after a new or changed scan, plant, cast of people, shelf of goods, vehicle or mounted place, and after an engine update that brings any of those. Maps, streets and fronts do not matter.

`pack.gd` also walks every mounted place under `res://places/<id>/`, packs its `*.leaf.bin` foliage sheets into `data/pictures`, ensures every image's `.import` sidecar matches `place.package.json`'s optional `"pictures"` rules (defaulting to VRAM compression with mipmaps), and runs Godot `--import` when any `.import` sidecar was updated or has not yet built its compressed `.ctex`. For stripped exports, keep `packed.json` beside the `.bin` files. `Pictures` reads source hashes there only when raw files are absent. A missing or malformed entry falls back to the normal image loader, which needs the raw file. `packed.py` checks both `data/pictures/packed.json` and mounted place `.import` sidecars.

The first time takes some four seconds for each million pixels: two minutes for a quarter of Saigon and nine for Ocean Park, on four cores that others used as well. After that only what is new is packed. A game started from the editor's program without it says so once.

```sh
"$PYTHON" atum/tools/play/packed.py game || "$GODOT" --headless --path game --script "$PWD/atum/tools/play/pack.gd"
```

## What `bar.py` can and cannot tell

It cuts a picture into squares of 20 pixels, asks the plan of the town what each looks at and how far away it is, and takes the middle one of many. `fine` is detail of up to about three
pixels against the mean, in percent: grain, chips, fine cracks. `broad` is detail up to about ten: joints, stains, patches. Pictures that it was tried on, December 2026:

| | road at 5 m, fine / broad | pavement at 5 m | wall at 5 m |
| --- | --- | --- | --- |
| A new place before there were finishes (4 to 7 views) | 0.1 to 0.6 / 0.1 to 0.9 | 0.0 to 0.6 / 0.0 to 1.0 | 0.0 / 0.0 to 0.1 |
| Ocean Park, Hanoi, 24 December (2 views) | 0.6 and 1.1 / 0.3 | 0.9 / 0.9 | 0.4 / 0.8 |
| A new place with a finish (7 views) | 2.5 to 4.1 / 2.1 to 3.3 | 1.7 to 3.7 / 2.5 to 6.7 | 1.9 to 2.6 / 2.4 to 2.7 |
| Malibu (2 views) | 10.5 and 10.7 / 4.0 | 2.3 / 1.3 | not in the picture |
| Photographs of Hanoi (4 and 2) | 5.1 to 13.2 / 1.5 to 3.4. One from a moving car: 1.6 / 0.8 | 19 and 20 / 7.5 and 8.4 | not in the picture |

At night photographs of streets had 0 to 8 percent of black and 30 to 53 percent of bright pixels, the bare place 12 to 31 and 0 to 0.5.

- **It finds what is bare.** It cannot say that a surface is right, or beautiful, or like its place. Noise passes. So does a street full of stand-ins.
- **A true smooth thing can fail**: fresh asphalt, a clean wall in even light, a picture blurred by speed or taken in fog. Then say so and leave it.
- **More is not better.** Above the bar the number says nothing. Do not tune for it.
- **Dropped:** detail at 15 m, because kerbs, posts and shadows gave a street of plain colours as much as Malibu has. An empty sky, because half of the photographs have one. Both are still printed.
- **Walls** were tried on renders only: no photograph at hand shows one at 5 m without windows. Treat that line as weak.
- What stands along the kerb and how often a front repeats are counted in the data of the place, only where `tools/finish` or `tools/fronts` made them, and have no photograph behind them.
- Trees, cars and people are not in the plan. The middle of many squares forgives a few of them, not a view full.

## Play in a browser

A place made for a real graphics card does not run in a browser. `stream/` runs it on a computer that can and sends its picture and sound to one that need not: a phone, a tablet, a
laptop. It suits somebody who is to look at a build today, without a package to install.

- **Needs** Node 22, `ffmpeg` with H.264, and a Godot project with a main scene. The project does not have to know about it, and nothing is installed. The scene
  stands in a view of its own: `get_tree().current_scene` is empty there, so a game that changes or reloads its scene through the tree does not work yet. Nor does one that stands still
  when `RenderingServer.render_loop_enabled` is off, as places from the starter did until this change. Take that line out of `main.gd` there.
- **Who gets in:** it listens on this computer alone. Put a private network with https in front and name it: `tailscale serve --bg --https=8448 http://127.0.0.1:8010` and `--host
  machine.name.ts.net`. Browsers show the picture only over https. There is no password, so never on the open internet: whoever opens the page plays the game on this computer.
- **When it runs:** from the first visitor until `--idle` seconds after the last. The game is then closed as by its window, and has eight seconds to save. Whoever comes back meanwhile waits for it: there
  are never two games on one save. `--home` gives it saves of its own.
- **Several visitors:** the newest plays and the others watch.
- **Phone:** the stick presses W A S D. Name a button for every other key that matters: `--touch "E:Use,Space:Jump"`. One finger anywhere else drags the view.
- **Mouse:** if the place catches the mouse, a click on the picture catches it in the browser too. Escape lets go and reaches the game.
- **Speed:** `--share 75` draws the 3D at three quarters of the width and height and scales it up. `?numbers` behind the address tells how many pictures a second there are, and how
  many are on their way. Malibu reaches 28 to 29 at rest on an M2 mini with 8 GB at 1280 by 720
  that way and 22 to 25 while driving, Bixby the full 30. The first seconds are slower.
- **Once each picture:** the place's view is `UPDATE_ONCE`, and shaders get their time with `force_draw`. While a picture is read back Godot draws once more by itself, also with
  `render_loop_enabled` off, and before 25 December 2026 it drew the whole place twice every other time.
- **Delay:** two pictures to read back, and what the encoder and the network take. Nobody has measured the whole way from finger to eye yet.
- **Not there:** gamepads, a text field, a second game beside the first. Tried with Chrome only, as a desktop and as a phone that Chrome played.

## Checking paired cameras

Add `--match-camera` to `compare_views.py` when the two capture folders have a
`metrics.json` with a record from `lab/frame.gd` and an hour for every view.
The argument checks the PNG dimensions, forward and up axes, field of view,
hour and actual camera position before comparing pixels. It accepts 0.2 mm
of position error per coordinate and 0.00001 in each other component. A
portrait and a landscape camera can share a study. The recorded size of
each pair must match. The extra work reads two small JSON files and the
image headers. It has no runtime cost. Control the weather, simulation time,
graphics options and moving subjects separately. Two correctly matched
views can still differ because of those conditions.


## A game in the browser

`web/` holds what a page needs around Godot's own export for the browser (Compatibility, WebGL 2, without threads). `godot/browser.py` in Wanderlust uses all of it in one command.

| | |
| --- | --- |
| `join.py`, `slim.py` | Small pieces of a scene joined by material, and no number finer than one can see: fewer things to draw and less to send |
| `display/simple_files.gd` | Every shader file of a copy of the game, turned for the simple renderer |
| `web/shell.html` | The page: desktop loading and shader warm-up by default; with `window.atumWeb = { phone: true }` adds DPR cap, safe areas, landscape lock, audio unlock, CSS progress bar, watchdog and chapter volume loading |
| `web/ahead.js` | Shaders made while the files travel, from a list that a run of the game wrote |
| `web/renderer.js` | Five faults of the simple renderer (4.7) with non-WebGL2 and shader-structure guards, opt-in zero-allocation WebGL 2 state/IPC cache (`glCache`), honest `KHR_parallel_shader_compile` deferred verification (`parallelShaders`, strict switch `strictShaders`), and opt-in WebGL 2 texture-unit clash & limit checker (`checkUnits`, `maxTextureUnits`) |
| `web/heap.mjs` | Narrows Emscripten's `_emscripten_resize_heap` growth step in `index.js` (~4%, 8–16 MiB) instead of +20% / +96 MiB |
| `web/own.mjs` | Packs are owned once without a copy, evicted with `ArrayBuffer.transfer(0)` on `null`, or mounted on disk via `shelf.js` (`atumMount`). Applied by `pack.mjs` |
| `web/horizon.js` | What stands behind the houses, for a game in streets (512 bins on desktop, 256 bins + `Float32Array` on phones via `window.atumMobile` or `{ mobile: true }`; opt-in rebuild movement deadband via `horizonStep` / `horizonPad`) |
| `web/probe.js` | For measuring: what each kind of drawing costs, by leaving it out while the game runs |
| `web/pack.mjs`, `web/serve.mjs` | Cuts BOM-safe pieces, patches Godot 4.7.2 (`own`, `heap`, `trackFailures`, `connectAudio`, `serializeSync`), prepends `bridge.js`, optionally unpacks `.gdc` scripts when that shrinks `.br` (`--plain-scripts`), optionally shrinks textures least-coverage-first to fit budgets (`--budget`, `--vram-budget`, `--coverage`), optionally splits volumes (`--volumes`) and strips mobile mips (`--mobile`/`--lighten`), writes incremental Brotli copies, and serves them |
| `web/publish.mjs` | A page laid out by version (`v-<hash>/`, `part-<hash>/`) with `versions.json` clean-up; `--lean` keeps only `.br` copies; `--shared` moves pack pieces to a shared `p/<20-hex>` pool; `--budget MB` refuses an over-budget first visit before updating `index.html` |
| `web/steady.js` | Streams pack pieces through a bounded sliding window (6 desktop / 2 phone) with mid-piece resume, single pre-sized buffer (`readPack`), `once()` short-deadline fetch, and versioned Cache Storage (`atumSteady.piece`) |
| `web/shelf.js` | IndexedDB piece store on mobile and on desktops with `window.atumWeb.shelf === true` with an 80 MiB LRU and synchronous blob-URL reads so large packs stay off RAM |
| `web/lighten.mjs`, `web/regions.mjs` | Optional Godot 4.7.2 `.pck` v4 chapter splitter and ASTC 4×4 / ETC2 RG11 top-mip stripper, driven by a game's JSON config |
| `thin.gd` | `godot --headless --path COPY --script .../thin.gd -- res://folder ...`: compresses mesh attributes (40 → 24 B/vertex) and drops `shadow_mesh` on imported `.glb`/`.gltf` scenes in a disposable copy |
| `web/pack-select.js` | Real WebGL 2 4×4 compressed block upload + draw + `readPixels` probe (`window.atumPack`) that chooses `desktop`, `mobile` or `portable` packs and falls back to `portable` on failure |
| `web/bridge.js` | Laid before Godot's audio worklet by `pack.mjs`: when a picture comes late there is no sound to play, and instead of breaking off, the last moment goes on |
| `clicks.py` | Where a recording of a game breaks off, comes back or jumps |
| `web/courier.js` | Fetches files in a worker, so they go on coming while the game sets itself up. `later.gd` uses it if the page has it |
| `dressing/lighter_files.gd` | The lighter copies of large models, made beforehand instead of at every start |
| `onward/later.gd` | In the game: files that come while one plays, and whole folders as one parcel |
| `parcel.gd` | Makes such a parcel |

**If loading fails.** Export with `web/shell.html` and put `steady.js` and
`ahead.js` beside the engine script. A missing script, unsupported browser
feature or rejected startup leaves a message in place of the progress bar.
The page observes a separate `boot.pck` alongside the main download and
stops its 100 ms timer on failure. It adds no requests or timeout. The
loader still retries broken transfers and can skip the optional shader list.
Once Godot starts, the game handles its own errors.

**Shaders made ahead.** Godot makes a shader when something is first drawn with it and waits until it is there. In Malibu that froze a first visit for about a minute at the start, for ten seconds at dusk and up to six on the road. Each kept WebGL program costs about 1 MB in the renderer and GPU processes, and a full list for every hour and both screen densities has over two thousand, of which a morning drive uses only about six hundred. `ahead.js` therefore tags each program by **screen density** (ordinary `dpr <= 1` vs dense `dpr > 1`) and by **occasion** (`early` before `seen()`, `drive` after `seen()`, plus named occasions such as `dark`, `rain`, `foot`, `foot_dark`, `foot_rain`).

- **Recording:** set `window.atumAheadRecord = true` before the page begins, call `atumAhead.seen()` as soon as the first picture is there, and call `atumAhead.at(name)` whenever the occasion changes (both `linkProgram` and `useProgram` mark the active occasion and density). Save `atumAhead.list()` as `programs.json` beside the page. Record once on an ordinary screen and once on a dense screen, ending with an ordinary drive from the beginning on the dense screen so `early` and `drive` stay in drive order. Write the list again after shaders change.
- **In play:** `ahead.js` drops rows for the other screen density on load, compiles only `early` and `drive` at startup (finishing `drive` quickly while the curtain is still closed), and keeps the remaining occasions in compact typed arrays (~1 MB instead of ~28 MB of JSON). The game calls `atumAhead.soon(names[, urgent])` ahead of time (for instance from the clock before dusk, when rain begins, or when slowing to a stop); it compiles those programs in the background via `KHR_parallel_shader_compile` and returns a Promise that resolves when `atumAhead.readyFor(names)` (`atumAhead.pending(names) === 0`) becomes true. On a sudden jump in time, weather or place, the game can wait for `readyFor(names)` behind its curtain or hold the visual transition for the short moment while shaders compile in parallel. When an occasion ends, `atumAhead.over(names)` deletes unclaimed programs belonging only to ended occasions (and `seen()` automatically calls `over('early')` 22 s after opening).
- **`atumAhead.missed`** counts what the list lacks, **`hurried`** what was wanted before anyone had begun it. **Safari keeps no shader store and needs both at 0:** by-occasion `soon()` works identically there without `KHR_parallel_shader_compile`, compiling one program per tick ahead of time.

**When preparation stops.** Ending an occasion also releases anyone awaiting its cancelled work. A link refused by this graphics card is left for Godot to report. If a parallel link has still not completed after 60 seconds, the page releases its unclaimed programs and lets Godot continue. The game's curtain and sky holds each use `hold_limit_ms` (20 seconds by default).

**Memory of the packs.** Godot 4.7 copies each pack as it lays it into the browser's file system, and the first copy stays until the browser next tidies up. On an invented game with one file of 150 MiB the page held 301 MiB at its first line and six seconds later, and 151 MiB with `own.mjs` (Chrome 159 on an M2 mini, three runs each in turns, the same number every time). A phone ends a page that goes over its limit, so the worst moment counts. Saves, parts of buffers and the engine's own memory are copied as before, and another Godot version whose line differs stops `pack.mjs` with a message.

A game may go further and let a pack go once all that was in it has been made: `own(js, names, temporary)` takes a pattern for such paths, and `engine.copyToFS(path, null)`, once the game runs, then removes the file and its memory together. In the game this comes from the page held 723 MiB after a fight and then 282, with this and with packs that carry less (one run each). Turn `index.js` before `pack.mjs` runs: it leaves a page alone that is turned already, and squeezes what it finds. It is off in `pack.mjs`, because whatever Godot still reads from that pack later fails. Put in it only what the game holds on to, and travel through every place and mode before believing it.

**Behind the houses.** `atumHorizon.create(JSON.stringify([walls, boxes]))` takes walls as `[x, low, z, half width, top, half depth]`, one after another, and what may be hidden as `[x, y, z, x, y, z]`. `update(x, y, z, true, planes)` returns what changed as text: `-3` hides the third box, `3` shows it. `planes` is the camera's frustum as a flat JSON list of normal and distance, and may be left out. Call it only when the camera has moved.

- It errs towards drawing. Give walls that lie inside the real ones (8 cm was enough), and boxes that lie outside what they stand for, tops of hills included.
- Turning on the spot costs a fifth of a step to the side (0.29 against 1.54 ms for 400 walls and 1,200 boxes in Node on an M2), because the horizon depends on the place alone.
- What is hidden must still throw its shadow into the picture: keep a second node that only throws shadows, and turn its `visible` on and off, never its shadow setting. A node set from "shadows only" to "off" is drawn.
- It is no help on open ground, and the camera's near plane must not be beyond 10 cm.

**What a kind of drawing costs.** Load `probe.js` before everything else, turn the browser's pacing off, hold the scene still and ask `await atumProbe.compare(['skin', 'sun', 'lamp', 'main'])`. See [the order of work](../../PLAYBOOK.md#making-the-browser-build-faster).

**A page for one computer** needs no more than `node web/serve.mjs FOLDER`. No special headers are needed, because the export has no threads.

### Desktop and phone pages

One set of files in `tools/play/web/` serves both an open-world desktop page and a phone chapter page. All phone behaviour is off by default.

**Desktop page (open world or plain export):**

1. Export from Godot 4.7.2 (Compatibility, WebGL 2, no threads) using `tools/play/web/shell.html` as the Custom HTML Shell, leaving `Head Include` empty (or setting title/text overrides only).
2. Copy `ahead.js`, `horizon.js`, `renderer.js`, `courier.js`, `steady.js` and `shelf.js` beside `index.html` (plus optional `programs.json`, `boot.pck`, and `parts/`).
3. Pack and publish:
   ```sh
   node tools/play/web/pack.mjs EXPORT
   node tools/play/web/publish.mjs EXPORT SITE --days 30
   node tools/play/web/serve.mjs SITE --port 8020
   ```
   `pack.mjs` cuts `index.pck` and `boot.pck` into BOM-safe 16 MiB pieces, patches Godot 4.7.2's `index.js` (`own`, `heap`, `trackFailures`, `connectAudio`, `serializeSync`), prepends `bridge.js` to `index.audio.worklet.js`, and writes incremental `.br` copies. `shell.html` leaves DPR, orientation and `shelf.js` untouched, warms `programs.json` through `ahead.js`, preloads `boot.pck` if present, and loads `index.pck` in a single pre-sized buffer through `steady.js` (6-way sliding window, Cache Storage on `/v-<hash>/`).

**Phone page (chapter volumes, disk-backed packs, lighter meshes and textures):**

1. On a **disposable copy** of the project with mobile textures (`import_etc2_astc=true`, `for_mobile=true`, `for_desktop=false`), optionally shrink imported meshes before exporting:
   ```sh
   "$GODOT" --headless --path COPY --script /path/to/tools/play/thin.gd -- res://art/buildings res://art/props
   ```
2. In the Web export preset's `Head Include`, enable phone mode and name any chapter options:
   ```html
   <script>window.atumWeb = { phone: true, bootVolume: 'harbor', volumePrefix: '/tmp/harbor-', warmVolumes: ['island'] }</script>
   ```
3. Pack and publish with `--mobile`, optional `--volumes config.json`, `--lean` and `--shared`:
   ```sh
   node tools/play/web/pack.mjs EXPORT --mobile --volumes volumes.json --lean
   node tools/play/web/publish.mjs EXPORT SITE --days 30 --lean --shared
   node tools/play/web/serve.mjs SITE --port 8020
   ```
   `pack.mjs --mobile` strips top mip levels of ASTC 4×4 and ETC2 RG11 textures (`lighten.mjs`), splits chapters per `volumes.json` (`regions.mjs`), cuts BOM-safe 1 MiB pieces so `shelf.js` can seek by division and read synchronously without UTF-BOM corruption, and writes `window.atumVolumes` beside `window.atumPieces`. `publish.mjs --shared` stores pieces in `SITE/p/<20-hex>(.br)` so phone updates download only changed pieces; `versions.json` clean-up removes a piece from `p/` only once no kept version uses it.

**Picking a GPU texture family (`web/pack-select.js`):** load `pack-select.js` before startup and call `atumPack.pick()` (or set `window.atumWeb = { packs: { desktop: 'my.desktop.pck', mobile: 'my.mobile.pck', portable: 'index.pck' } }`). It uploads real 4×4 DXT1/DXT5/RGTC_RG or ETC2_RGB8/ETC2_RGBA8/ETC2_RG11 blocks to a disposable WebGL 2 context, draws a triangle, and verifies `readPixels` within ±8 before trusting the extension. Call `atumPack.failed()` on texture/pack failure to rewrite `#pack=portable` and reload once.

**Options reference:**

| Where | Option | Default | Effect |
| --- | --- | --- | --- |
| `window.atumWeb` | `phone` | `false` | Enables coarse-pointer mobile detection (`window.atumMobile`), DPR cap, landscape lock, `audioSession='playback'`, Android fullscreen on first tap, and `shelf.js` |
| `window.atumWeb` | `maxDpr` | `2` | Upper cap on `devicePixelRatio` when `atumMobile` is true |
| `window.atumWeb` | `landscape` | `true` | Forces landscape `innerWidth`/`innerHeight` and shows the rotate overlay when portrait (`atumUpright(cb)`) |
| `window.atumWeb` | `bootVolume` | unset | Volume ID preloaded beside `index.pck` and evicted on `window.atumReady()` |
| `window.atumWeb` | `volumePrefix` | `'/tmp/atum-'` | Emscripten MEMFS path prefix for mounted/evicted chapter volumes (`<prefix><id>.pck`) |
| `window.atumWeb` | `warmVolumes` | `[]` | Volume IDs that `shelf.js` gently prefetches when mounted |
| `window.atumWeb` | `shelf` | `false` | Set to `true` to use IndexedDB on desktop without enabling phone controls or changing desktop concurrency. `steady.js` bypasses Cache Storage when the shelf owns pieces. |
| `window.atumWeb` | `shelfRoom` | `80 MiB` | In-RAM LRU ceiling for `shelf.js` |
| `window.atumWeb` | `shelfDb` | `'atum-shelf'` | IndexedDB database name for `shelf.js` |
| `window.atumWeb` | `watchdogMs` | `180000` | Milliseconds without `atumProgress()` before showing `text.slow` and Retry (`0` disables) |
| `window.atumWeb` | `paceKey` | `'atum-pace'` | `localStorage` key remembering build time across visits |
| `window.atumWeb` | `title`, `subtitle` | `$GODOT_PROJECT_NAME` | Overrides heading and optional `<small>` subtitle |
| `window.atumWeb` | `text` | plain English | Overrides any player-facing string (`loading`, `retrying`, `preparing`, `starting`, `retry`, `reload`, `slow`, `loadFailed`, `soundDesktop`, `soundTouch`, `turnPhone`, `missingEngine`, `missingLoader`, `unsupported`, `startFailed`) |
| `window.atumWeb` | `packs` | `desktop.pck`, `mobile.pck`, `index.pck` | Filenames or pack definitions for `pack-select.js` |
| `window.atumWeb` | `glCache` | `false` | Opt-in (`true` or `'mobile'`, also `?glCache=1`/`0`): zero-allocation WebGL 2 state deduplicator and sync IPC query cache (`getParameter`, `checkFramebufferStatus`) in `renderer.js`; resets cleanly on `webglcontextlost`/`webglcontextrestored` |
| `window.atumWeb` | `parallelShaders` | `false` | Opt-in (`true` or `'mobile'`, also `?parallelShaders=1`/`0`): avoids serial `COMPILE_STATUS`/`LINK_STATUS` stalls when `KHR_parallel_shader_compile` is present, then polls `COMPLETION_STATUS_KHR` asynchronously, checks the real status (deferring `deleteShader`/`deleteProgram` until checked), and reports broken shaders loudly in `console.error`, `window.atumRenderer.shaderErrors`, `atum-shader-error` event and a `#atum-shader-error` page alert |
| `window.atumWeb` | `strictShaders` | `false` | Forces the old synchronous `COMPILE_STATUS`/`LINK_STATUS` behaviour even when `parallelShaders` is enabled (also `?strictShaders=1`). Synchronous strict checking is already the default when `parallelShaders` is off |
| `window.atumWeb` | `onShaderError` | unset | Optional callback `({ kind, log, time })` invoked when `parallelShaders` detects a failed compile or link |
| `window.atumWeb` | `checkUnits` | `false` | Opt-in (`?checkUnits=1`): tracks used WebGL 2 programs and exposes `window.atumRenderer.checkUnits()` to detect two different sampler types sharing one texture unit (`clashes`) or exceeding `MAX_TEXTURE_IMAGE_UNITS` (`overLimit`) |
| `window.atumWeb` | `maxTextureUnits` | `0` (off) | Opt-in (`?maxTextureUnits=16`): caps reported `MAX_TEXTURE_IMAGE_UNITS` (and combined = 2×) to test constrained 16-unit WebGL 2 devices |
| `window.atumWeb` | `horizonStep` | `0` | Opt-in wall-horizon rebuild deadband in metres (e.g. `0.35`): rebuilds `horizon.js` only after the camera moves farther than `horizonStep` from the last rebuild |
| `window.atumWeb` | `horizonPad` | `0.05` (`max(0.05, step + 0.1)` if `horizonStep > 0`) | Outward frustum clip padding in metres for `horizon.js` |
| `pack.mjs` | `--mobile` | off | 1 MiB BOM-safe pieces, enables `lighten.mjs` (override with `--no-lighten`), Brotli q=5 on binary pieces |
| `pack.mjs` | `--plain-scripts` | off | Unpacks Zstd-compressed `.gdc` scripts (`script_export_mode=2` -> `1`), measures Brotli `.br` before vs after, and keeps whichever is smaller |
| `pack.mjs` | `--budget MB` / `--vram-budget MB` | off | Shrinks mip-chained `.ctex` textures (lowest `--coverage` first, down to `--min-texture`, default 64 px) until `.br` transfer and/or VRAM fits; throws a plain error if it cannot fit |
| `pack.mjs` | `--coverage FILE` | unset | JSON map (`{"name": area}` or `{"maps": {"name": {"area": ...}}}`) ordering which textures shrink first under `--budget` |
| `pack.mjs` | `--volumes FILE` | off | Splits `index.pck` using a JSON config (`keep`, `volumes`, `plans`, `meshFallback`, `volumePrefix`, `lighten`) |
| `pack.mjs` | `--lighten` / `--no-lighten` | on with `--mobile` | Strips top ASTC 4×4 / ETC2 RG11 mips inside `.pck` |
| `pack.mjs` | `--lean` | off | Removes uncompressed copies beside `.br` files (keeps `index.html`). Start from a fresh export before packing again. |
| `publish.mjs` | `--shared` | off | Moves pack pieces into `p/<20-hex>(.br)` with `versions.json` reference-counted clean-up |
| `publish.mjs` | `--budget MB` | off | Checks first-visit `.br` transfer size before writing `index.html`; throws a plain error if over budget |
| `horizon.js` | `create(src, { mobile, width, step, pad })` | `window.atumMobile`, `step: 0`, `pad: 0.05` | 256 bins + `Float32Array` on phone; 512 bins + `Float64Array` on desktop; optional rebuild deadband (`step`) and frustum padding (`pad`) |

**Costs and limits:**

- **Phone speedups are opt-in and unmeasured on a real iPhone:** `glCache`, `parallelShaders` and `horizonStep` all stay OFF unless a game enables them because they have only been measured in a slowed Chrome (on *Veil* and on an invented 400-mesh Godot 4.7.2 Web export in Chrome 159 at 4× CPU throttle: 4,104–4,106 redundant GL calls skipped/frame, 228 shader status stalls skipped at boot, uncapped frame mean 8.17–14.96 ms OFF vs 6.65–13.74 ms ON across 3 alternating turns with host noise), not yet on a real iPhone. `horizonStep > 0` trades strict per-frame conservativeness for fewer horizon rebuilds (objects may briefly stay culled across up to `step` m when peeking round a corner).
- **Godot 4.7.2 template coupling:** `own.mjs`, `heap.mjs`, `trackFailures`, `connectAudio`, `renderer.js`, `regions.mjs` and `lighten.mjs` match exact Godot 4.7.2 JS/GLSL/PCK/CTEX formats. Each fails loudly if a future Godot patch changes them; re-check after any template upgrade.
- **Phone memory ceiling:** iOS WebKit enforces ~2 GiB across **page + GPU processes combined**. `shelf.js` caps open pieces at 80 MiB (sync blob-URL XHR ~2 ms each); `thin.gd` halves mesh VRAM by compressing vertex attributes and dropping `shadow_mesh`; `lighten.mjs` strips only 16-byte 4×4 blocks (`ETC2_RG11` format 28 and `ASTC_4x4` format 35) whose dimensions halve cleanly on 8-pixel boundaries.
- **Real hardware limits:** Automated Node and headless Godot tests verify every contract on invented data, but cannot confirm iOS Jetsam thresholds, Safari `audioSession` under the hardware mute switch, IndexedDB connection drops during app switching, real touch/fullscreen orientation locks, or GPU compressed-block drivers — test those on a real phone before release.

### Time for optional draws

After the early programs link, `atumAhead.bootBudgetMs` allows 180 ms by default for optional pipeline warm-up. Outstanding work carries on after boot. This budget is checked between batches. It bounds neither the earlier linking stage nor the cost of one graphics call. Compare repeated visits on the same graphics device at the same density.

### Vertex inputs on first visit

A recorded pipeline can have a disabled array for an integer input. WebGL 2
uses a context-wide constant there, even on a new vertex array object. During
preparation, `web/ahead.js` consults the linked shader, uses a floating point, signed or
unsigned constant where needed and puts the original typed value back
after each draw. It skips incompatible enabled arrays. No extra fields are
required in a recording. Run `node tests/page.mjs` at the repository root to
exercise the constant, mismatch and restoration cases.

## Places as packages (`place.package.json` and `place.py`)

A reusable place (streets, terrain, buildings, lighting facts, local assets and credits — no storyline, missions or cast) lives in its own small Git repository with heavy built files stored as `store.py` packs. Games mount it read-only under `res://places/<id>/` and record what they took in `places.lock.json`, instead of unpacking place files into `game/data/` where game edits and place updates collide.

**Why `place.package.json` is not `game/data/place.json`:** `starter/place/game/data/place.json` already holds a town's geographic and finish-pack facts (`latitude`, `finish`, `floors`, `blocks`) read by `starter/place/game/main.gd`, `tools/streets/build.py` and `tools/finish/dress.py`. A place package can be a town that already has `data/place.json`, a road, an authored city or an interior. Giving the root package manifest its own name (`place.package.json`, matching `atum.lock.json` and `places.lock.json`) avoids breaking `starter/` or `tools/streets`, avoids colliding with Node's `package.json`, and avoids having two different `place.json` files inside one place repository.

### Package layout and `place.package.json` (format 1)

```text
<place-repo>/
  place.package.json   # package manifest (mounted at res://places/<id>/place.package.json)
  CREDITS.md           # full source, licence and SHA-256 table (always mounted)
  store.json           # optional store.py list for heavy built packs
  data/                # text/JSON data in Git (listed in "holds")
  assets/              # small place-only assets in Git (listed in "holds")
  scenes/              # optional scenes in Git (listed in "holds")
  built/               # heavy built binaries kept out of Git, fetched via store.json
  sources/             # dev-only raw inputs and build scripts (NOT in "holds")
  tests/               # dev-only place checks (NOT in "holds")
```

```json
{
 "format": 1,
 "id": "salt_bay",
 "holds": ["data", "assets", "scenes"],
 "engine": "0123456789abcdef0123456789abcdef01234567",
 "credits": "CREDITS.md",
 "store": "store.json"
}
```

- `format`: `1`. Unknown format numbers are refused.
- `id`: `[a-z0-9][a-z0-9_-]*` (max 64 chars). Mounts at `res://places/<id>/`.
- `holds`: relative POSIX paths in Git to mount into a game. Dev-only folders (`sources/`, `tests/`) stay out. `place.package.json` and `credits` are mounted automatically.
- `engine`: full 40-hex Atum World commit SHA this place requires at minimum. `place.py` verifies `atum.lock.json` equals it or descends from it (`git merge-base --is-ancestor`).
- `credits`: relative path to a non-empty credits file in the commit (usually `CREDITS.md`).
- `store` (optional): relative path to a `store.json` in the commit; omit for text-only places. Every pack in that `store.json` is fetched and verified via `store.py` and unpacked into the staged mount before swap. Keep dev-only source packs in a separate file (e.g. `sources/store.json`).
- `store_strip` (optional): relative POSIX directory prefix (e.g. `"game/"`) stripped from unpacked `store.json` paths whose `holds` all lie under it, *after* `store.unpack()` verifies the archive against its unchanged `holds`, `leave`, `size`, `files`, `contents` and `sha256`. Lets a place carry over immutable packs from an earlier layout without rebuilding them.
- `optional_packs` (optional): list of pack names in `store.json` that may be absent from the configured store/mirror/cache. Missing optional packs are skipped with a warning and recorded in `places.lock.json` under `"missing_packs"`, while corrupt or hash-mismatched optional packs still fail hard. Re-running `place.py take` once those packs arrive mounts them incrementally while hard-link-reusing unchanged packs.
- `shared` (optional): list of Atum World's own folders under `assets/` that the place draws with (e.g. `["assets/plants/street", "assets/sand/beach"]`). `place.py take --engine ENGINE` brings the ones that the game has not got through the game's own `engine.py add`; without `--engine` it prints that command. `place.py check` and `place/mounted.gd` refuse while one is missing, so a place never stands half dressed.
- `pictures` (optional): declarative texture import settings for `.png`, `.jpg`, `.jpeg` and `.webp` files in the mounted place (since place packages may hold no `.import` files). Supports `"default"` and ordered `"rules"` (`match` POSIX glob with `*`, `?`, `**`; required non-empty `"why"`; any of `mode`: `"vram"` | `"lossless"`, `mipmaps`: `true` | `false`, `high_quality`: `true` | `false`, `normal_map`: `"auto"` | `"enabled"` | `"disabled"`). When `"pictures"` is declared, `place.py take` writes the matching `.import` sidecars immediately before Godot `--import`; when omitted, `tools/play/pack.gd` and `packed.py` default mounted place images to `mode: "vram"` and `mipmaps: true`.

### Read-only mounts, `.import` sidecars and `.godot/imported/` (measured in Godot 4.7.2)

Measured directly with Godot 4.7.2 (`--headless --import` followed by loading a `.tscn`, `.png` and `.json` under `res://places/<id>/`):

- If directories under `res://places/<id>/` are `0555`, Godot `--import` fails with `ERROR: Cannot open file from path '.../swatch.png.import'` even when `.import` already exists, and `load()` fails for imported textures and scenes referencing them.
- If **files are `0444`** (`0555` for executable `100755`) and **directories are `0755`**, Godot `--import` succeeds with zero errors, writes local `<asset>.import` / `<file>.uid` sidecars beside the read-only files, writes compiled `.ctex`/`.scn`/`.md5` artifacts into the game's writable `res://.godot/imported/`, and scenes, textures, JSON and `.bin` files load cleanly.
- `place.py` therefore mounts files `0444`/`0555` and directories `0755`, refuses `.import`/`.uid` files inside the place repository itself, and `place.py check` ignores `.import`/`.uid` sidecars only when their source file is tracked in `places.lock.json` (catching orphan `.import` files as `extra`).

### Layering game state over a read-only place

Games never edit files under `res://places/<id>/`. Keep game-specific overrides (locked doors, mission cast, props, tuning) in the game's own folder (e.g. `res://data/overlays/<id>/doors.json`) and merge them at load time with `addons/anka_world/place.gd`:

```gdscript
const Place := preload("res://addons/anka_world/place.gd")
var doors := Place.load_data("salt_bay", "data/doors.json", "res://data/overlays/salt_bay/doors.json")
var layered := Place.load_layers("salt_bay", "data/doors.json", ["res://data/overlays/salt_bay/doors.json", "res://data/overlays/salt_bay/night.json"])
var shader_path := Place.resolve("salt_bay", "assets/sky.gdshader", "res://shaders/sky.gdshader")
```

`Place.merge(base, over)` implements RFC 7396 JSON Merge Patch without mutating inputs: dictionaries merge recursively, `null` removes a key, and lists or scalars replace wholesale. `Place.has(id)` checks whether a place is mounted, `Place.mounted()` lists every mounted place ID under `res://places/`, `Place.exists(id, rel)` checks a mounted file, `Place.ref(id, value)` resolves a package-relative path (passing through explicit `res://` paths), `Place.find(ids, rel)` finds the first mounted place containing `rel`, `Place.resolve(id, rel, overlay)` prefers an existing game-side file over the mounted one, and `Place.read_json()` logs a parse error via `push_error()` instead of silently returning `null` on malformed JSON.

### How to take a place in a game

1. Pin Atum World first so `atum.lock.json` exists at the game root (`python3 engine.py update ENGINE SHA`).
2. Add `game/places/` to `.gitignore` if the place has heavy `store.py` packs (keep `places.lock.json` in Git).
3. Mount the place from a clone of the place repository at an exact commit:
   ```sh
   python3 atum/tools/play/place.py take ../place-repo FULL_40_HEX_SHA \
     --branch main --store /path/to/store --engine ../atum-world
   ```
   Pass `--pack NAME` (repeatable) to mount only a chosen subset of `store.json` packs (explicitly named packs must exist and are never skipped even if listed in `optional_packs`). Pass `--mirror WHERE`, `--cache DIR` or `--offline` (or set `ATUM_STORE_MIRROR`, `ATUM_STORE_CACHE`, `ATUM_OFFLINE=1`) to use a local mirror folder, HTTPS mirror, or local pack cache without `--store`. Omit `--store` for text-only places; omit `--engine` when `atum.lock.json` is at the exact commit named in `place.package.json`. Add `--project .` if `project.godot` sits at the repository root instead of `game/`.
4. Import assets in Godot and check integrity:
   ```sh
   "$GODOT" --headless --path game --import
   python3 atum/tools/play/place.py check
   ```
5. Make sure `game/export_presets.cfg` includes `places/*.bin,places/*.txt,*CREDITS.md` (already in `starter/place/game/export_presets.cfg`) and any other non-imported extensions the place carries.
   - **Mac export:** `GODOT="$GODOT" python3 atum/tools/play/package_mac.py game build/app --version 0.1.0` checks left-out files and writes every mounted place's `CREDITS.md` into `NOTICES.txt`.
   - **Web export:** run `python3 atum/tools/play/package_mac.py game --check Web --notices build/web/NOTICES.txt` before `node atum/tools/play/web/pack.mjs build/web` and `publish.mjs`.
6. To update later, run `place.py take` with the new commit SHA. Taking the same commit again does nothing when nothing changed; updating to a new commit reuses verified unchanged packs via hard links (`os.link`) without re-fetching or decompressing them, preserves Godot `.import`/`.uid` sidecars for unchanged files (dropping stale sidecars for changed or removed files), and rolls back cleanly on any broken download or interruption. To remove a place cleanly: `python3 atum/tools/play/place.py drop ID`.

### How to make a place package from an existing game

Use this sequence when splitting a built place (for example a ~190 MB town) out of an existing game repository:

1. **Separate place from story.** Inventory every folder in the game and list what belongs to the place (geography, built town/finish/terrain, local place-only assets, `CREDITS.md`, raw rebuild recipes in `sources/`) vs what stays in the game (storyline, missions, dialogue, cast, player/mission vehicles, game UI, saves, story overlays). Keep reference-only or private photos out of Git and out of `store.py` packs.
2. **Create the place repository** with `data/`, `assets/`, `scenes/` (if any), `built/` (gitignored), `sources/` and `CREDITS.md`. Copy only cleared place files — no `addons/anka_world/`, no `atum/`, no `.import`/`.uid` files, and no story files.
3. **Pack heavy built directories with `store.py`:**
   ```sh
   python3 atum-world/tools/play/store.py put store.json town built/town --store /path/to/store
   python3 atum-world/tools/play/store.py put store.json pictures built/pictures --store /path/to/store
   ```
   Verify `built/` is in `.gitignore` so only `store.json` (hashes and filenames) is committed to Git, keeping the Git repository small (~1–25 MB). Put any dev-only source packs in `sources/store.json`, not root `store.json`.
4. **Write `place.package.json`** at the root of the place repository with `format: 1`, `id`, `holds` (Git folders to mount, excluding `sources/` and `tests/`), `engine` (the minimum Atum World 40-hex commit the place needs), `credits: "CREDITS.md"`, and `"store": "store.json"` (if it has packs).
5. **Audit `CREDITS.md`** so every map, survey, scan, font and recording carried in Git or `store.json` has maker, address, date, licence, use and SHA-256. Commit and push the place repository.
6. **Switch the consumer game:** remove the old unpacked place copies and custom sync scripts, run `place.py take` to mount at `res://places/<id>/`, point loaders at `res://places/<id>/...` (layering game-only data via `addons/anka_world/place.gd`), run `godot --headless --path game --import`, `place.py check`, `package_mac.py --check Web` / Mac build, and compare fixed views before and after.

### Costs and limits

- **Cost:** `place.py check` hashes every mounted file with streaming 1 MiB SHA-256 chunks (`~28–32 MiB` peak RSS on 80–190 MB mounts; ~0.4–1.8 s on SSD). `place.py take` deletes each compressed `.tar.xz` immediately after unpacking, moves unpacked files into staging with `os.replace`, and reuses unchanged packs on update via `os.link` (~1.15× final size peak disk on a 190 MB 4-pack first mount or single-pack update, down from 2.4–3.5× before). Re-running `place.py take` on the same commit skips staging and pack downloads completely. `engine.read_tree()` batches Git blob reads via `git cat-file --batch`.
- **Limits:** `place.py` does not clone or `git fetch` repositories over the network (fetch the place and engine clones first, or use a store `https://` URL for packs). Files inside `res://places/<id>/` are `0444`, so editing them in the Godot editor is blocked by the OS; change the place repository and take a new commit instead.

## Linting GDScript (`lint.py`)

```sh
GODOT=/path/to/godot python3 atum/tools/play/lint.py .
```

Works whether `project.godot` sits at the repository root (as *Veil*) or in `game/` (as *Novino*). `lint.py` builds a temporary symlinked view of the project with a merged `project.godot` so it never edits your files, never leaves temp files behind, and never executes autoloads or game code. Clean projects finish in a single `godot --headless --check-only` startup.

- **Errors and warnings:** fails on every GDScript parse error, type error and high-signal Godot warning (`unassigned_variable`, `unassigned_variable_op_assign`, `unreachable_code`, `unreachable_pattern`, `standalone_expression`, `standalone_ternary`, `assert_always_false`, `confusable_identifier`, `confusable_local_usage`, `get_node_default_without_onready`, `onready_with_export`). Explicit `=0` suppressions in the project's own `project.godot` are respected. Pass `--strict` to also promote level-1 warnings in `project.godot`, or `--warning NAME` to add another warning.
- **Addon files in a game:** files under `addons/` are skipped and `gdscript/warnings/exclude_addons=true` is enabled, so a game only sees problems in its own scripts. Pass `--include-addons` (or name a path inside `addons/`) to lint addon code directly.
- **Why not `gdtoolkit` (MIT)?** `gdtoolkit` maintains a separate Lark grammar that lags behind Godot 4.x syntax and has no project context (`preload`, `extends`, `class_name`, engine API signatures, or Godot's type checker). It can reject valid Godot 4.7 code and miss real Godot errors, while adding an extra third-party Python dependency. Godot 4.7.2 itself is already installed wherever a project is built or tested.
- **Limits:** `lint.py` checks static parse, type and warning diagnostics; runtime errors in dynamically typed `Variant` calls still require running the game's tests.

## Pictures without a screen (`draw.py`)

```sh
GODOT=/path/to/godot python3 atum/tools/play/draw.py --path game --script res://tests/views.gd -- --pictures build/views
```

- **Linux without a display (CI or server):** when both `DISPLAY` and `WAYLAND_DISPLAY` are unset (or `--draw-software` is passed), `draw.py` runs Godot under `xvfb-run` with Lavapipe software Vulkan (`lvp_icd.json`, `VK_ICD_FILENAMES`, `VK_DRIVER_FILES`, `LIBGL_ALWAYS_SOFTWARE=1`) and `--audio-driver Dummy`. Requires `xvfb` and `mesa-vulkan-drivers`; if either is missing, it stops and says what to install.
- **macOS:** does nothing except invoke `GODOT` with the given arguments.
- **Honest about the card and speed:** prints which graphics device drew (`draw.py: card = ...`) and refuses speed or frame-rate runs (`numbers.gd`, `*bench*.gd`, `--draw-speed`, `--benchmark`, `--speed`) under software rendering, because Lavapipe checks pictures only and never measures real GPU speed.
- **Real pictures only:** reuses `verify_views.py` (`verify_folder` / `check_image`) on any folder passed via `--draw-pictures DIR` or Godot's `-- --pictures DIR` / `-- --capture DIR` (using `views.json` + `metrics.json` when present, or checking every PNG otherwise). Blank, all-black, flat or missing pictures fail the run.
- **`check.py` integration:** add `"draw": true` (and optional `"screen"`, `"pictures"`, `"views"`, `"require"`) to a row in `tests/checks.json` to run that row through `draw.py` without `--headless`. Existing rows without `"draw": true` keep running headlessly as before.
- **Limits:** software Vulkan is slow and memory-heavy in large cities; run one drawing process at a time on memory-constrained servers.

## Fast commit checks and used-module export lists (`engine.py`)

```sh
python3 engine.py check [--engine ../atum-world]
python3 engine.py modules [--exclude-filter | --json | --apply Web] [--extra MOD,...]
```

Both work in root-project repositories (as *Veil*) and `game/`-subfolder repositories (as *Novino*).

- **`engine.py check`** (fast enough for every commit, ~0.3 s offline): verifies `atum.lock.json` is whole and unchanged, checks that the pinned commit is equal to or newer than every place in `places.lock.json` (and optional `"engine"` in `try.json`), and checks that every `res://addons/anka_world/...` file referenced by the game's code exists in the pinned copy. Pass `--allow-deferred-assets` in a light checkout where gitignored `assets/` trees have not been filled yet.
- **`engine.py modules`**: scans the game's `.gd`, `.gdshader`, `.gdshaderinc`, `.tscn`, `.tres` and `project.godot` (skipping `tests/` unless `--include-tests`), follows all static `preload`, `load`, `extends`, `#include` and resource paths transitively through `addons/anka_world/`, warns on stderr about any runtime-assembled addon paths or non-literal `load(...)` calls, and prints the Godot `exclude_filter` for every unused module and loose root file. `--apply PRESET` updates `exclude_filter` for `PRESET` in `export_presets.cfg` while preserving all non-addon excludes.
- **Limits:** static tracing cannot know what a runtime-constructed string will load; heed the warnings and pass `--extra mod1,mod2` for any dynamically loaded module, then test the exported `.pck` or build.

## Offline and mirrored packs (`store.py`)

```sh
python3 atum/tools/play/store.py get store.json --offline
python3 atum/tools/play/store.py get store.json --mirror /path/to/mirror --cache ~/.cache/atum/store
python3 atum/tools/play/store.py get store.json --mirror https://mirror.example/packs
```

- **Lookup order for `get`:** (1) already-unpacked files in the place (verified by full SHA-256; succeeds offline with no store or mirror), (2) `--mirror` / `ATUM_STORE_MIRROR` (local folder or `https://` address), (3) local pack cache (`--cache` / `ATUM_STORE_CACHE`, default `$XDG_CACHE_HOME/atum/store` or `~/.cache/atum/store`, populated automatically on `https://` fetches or when `--cache` is set), (4) `--store` / `ATUM_STORE` / `"store"` in `store.json`.
- **Integrity and failure messages:** every mirror, cache and store file undergoes the same byte-size and SHA-256 check; a tampered or wrong-hash file in a mirror or cache fails immediately without silently falling back. With `--offline` (or `ATUM_OFFLINE=1`), no network request is ever opened. When a pack is missing from every checked source, `store.py` lists every location checked and whether offline mode skipped remote addresses.

## What games can delete after switching

- **Veil:** `tools/workshop/lint.sh` (replaced by `tools/play/lint.py`), `tools/workshop/draw.sh` (replaced by `tools/play/draw.py`), and the hand-maintained `addons/anka_world/<module>/*` list in `export_presets.cfg` (replaced by `engine.py modules --apply Web`).
- **Novino:** the light-checkout wrapper in root `engine.py` once using `engine.py check --allow-deferred-assets` (keeping only Novino's own `tools/disk.sh` check if still wanted in `tools/all.sh`), and any custom offline/mirror copy logic around `store.py`. (Novino's `tools/godot.sh` disk-space + single-Godot lock guard stays local unless a second game needs a machine-wide lock.)
- **Mirasa:** `foundation/assets/fetch.py` once its `manifest.json` packs move to `store.json` + `tools/play/store.py --offline --mirror --cache` (preserving the same SHA-256 check, local cache, mirror folder and offline guarantee).
