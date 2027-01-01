# play

Everything around a place: its pin, its tests, its pictures and its app. Python 3 only, Pillow for the pictures. A new place gets these through
`starter/new.py`. Each file explains itself with `--help` or in its first lines.

| File | Use |
| --- | --- |
| `engine.py` | Lives at the root of a place as a copy. `python3 engine.py update ENGINE SHA` |
| `check.py` | `GODOT=... python3 check.py tests/checks.json --together 4`, or `--shard 1/3` on each of three machines |
| `verify_views.py` | `python3 verify_views.py views.json CAPTURES --require trees.drawn` |
| `compare_views.py` | `python3 compare_views.py BEFORE AFTER --sheet changed.png --expect pier`: how far each fixed view moved, and those that did side by side |
| `package_mac.py` | `GODOT=... python3 package_mac.py game build/app --version 0.1.0`. Godot packs scripts, scenes, imported files and JSON by itself. Anything else must be in the preset's `include_filter`, and the tool names what is not. `NOTICES.txt` beside the app holds every credit and licence of the game and of Godot: pass both on together |
| `godot_notice.gd` | What Godot and the libraries in it ask to be told, as text. `package_mac.py` runs it |
| `mac_display.gd` | Both settings that a sharp picture on a Retina screen needs. `package_mac.py` runs it |
| `stream/serve.mjs` | `GODOT=... node stream/serve.mjs GAME --share 75`: the game runs here and is played in a browser elsewhere. See below |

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

## A game in the browser

`web/` holds what a page needs around Godot's own export for the browser (Compatibility, WebGL 2, without threads). `godot/browser.py` in Wanderlust uses all of it in one command.

| | |
| --- | --- |
| `join.py`, `slim.py` | Small pieces of a scene joined by material, and no number finer than one can see: fewer things to draw and less to send |
| `display/simple_files.gd` | Every shader file of a copy of the game, turned for the simple renderer |
| `web/shell.html` | The page: how far the loading is, then the game |
| `web/ahead.js` | Shaders made while the files travel, from a list that a run of the game wrote |
| `web/renderer.js` | Five faults of the simple renderer, mended |
| `web/heap.mjs` | Narrows Emscripten's `_emscripten_resize_heap` growth step in `index.js` (~4%, 8–16 MiB) instead of +20% / +96 MiB |
| `web/own.mjs` | The packs are not copied once more as the page lays them into the browser's file system. `pack.mjs` does it for `index.pck` and `boot.pck` |
| `web/horizon.js` | What stands behind the houses, for a game in streets: the browser build of Godot has no such thing |
| `web/probe.js` | For measuring: what each kind of drawing costs, by leaving it out while the game runs |
| `web/pack.mjs`, `web/serve.mjs` | Brotli copies, and a small server that hands them out, and parts of a film to whoever asks for a range |
| `web/publish.mjs` | A page laid out by version, so that an update never mixes with a game that is being played; `--lean` keeps only the packed copy, for a place that is far away or nearly full |
| `web/steady.js` | The game itself in pieces of 16 MB (`pack.mjs` cuts them), each asked for again until it is whole. Without it one break of the line while loading ends in no game |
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
