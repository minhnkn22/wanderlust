# The game in a browser

The shared half landed as Atum World #86, #87 and #88 (1bc5beff) and is pinned here.

**Decided by the owner on 27 December 2026:** Wanderlust is given out through the browser and runs on the player's own computer. An app with the full picture is an optional download. Both are one Godot project. Streaming from the owner's Mac stays for showing work.

## Why

The owner played the Bixby road as a stream and it lagged. Between that MacBook and the Mac mini a round trip took 160 to 320 ms by way of a relay in Sydney, and tests on the mini's graphics card had taken away most pictures for a minute and a half. A stream also needs a computer for each player.

## Where it stands

![Above the full renderer, below Chrome](../records/runs/engines/browser/full-and-chrome.webp)

Measured on 27 December 2026 in browsers without a window, everything from the computer's own disk. The MacBook drove for 38 s from the café on Assist, with the page that is there now.

| | First test, mini | MacBook (M2, 16 GB), Chrome, 2940 x 1660 | The same, Safari's engine |
| --- | --- | --- | --- |
| Frame | 50 ms, standing | 33 ms, at times 17 | 28 to 55 ms, 28 to 32 after half a minute |
| 95 of 100 frames within | not measured | 50 to 83 ms | 51 to 153 ms |
| Files that travel before the game begins | 257 MB | 106 MB | 106 MB |
| From opening the page to the game | 25 s, then up to a minute frozen | 17 s | 16 s |
| Longest pause on the road | 6 s | 0.2 s; one of 1.1 s in an earlier run, not explained | 0.3 s |

![Safari's engine on the MacBook](../records/runs/engines/browser/safari-on-the-macbook.webp)

The frame on the MacBook waits for its processor, not for its graphics card. The pages of its browser take 2.8 GB of memory and the graphics process 1.6 GB. Safari's engine is Playwright's WebKit; Safari itself has not been opened by anybody yet. The mini with 8 GB reaches 33 ms when nothing else runs and 50 to 150 ms when its own services are busy: a game this size needs more memory than that.

### Since then

The version with the rings gone, on the mini from its own disk, at the pixels of the owner's screen, 40 s of driving on Assist:

| | Chrome | Safari's engine | Firefox | A line of 4 MB/s, 160 ms, cut five times (1280 x 720) |
| --- | --- | --- | --- | --- |
| The game file has come and it sets up | 89 MB | 89 MB, twice that unpacked | 89 MB | 89 MB |
| One can drive after | 16 s, 141 MB | 23 s | 34 s, 137 MB | 55 s, 169 MB, with what was sent twice |
| Of that nothing moves for | 10 s | 11 s | 12 s | 11 s |
| Frame in the middle | 33 ms | 45 to 60 ms | 60 to 460 ms | 17 to 33 ms |

The goal is a steady 33 ms on an M2 MacBook and less than 100 MB before one drives off. **The second is not reached:** the game's own file is 89 MB, and by the time the curtain opens some 35 to 50 MB of road and people have come beside it. Not all of that is needed by then; on a fast line more comes simply because there is time.

## How it is built

```sh
ATUM=../anka-world GODOT=/path/to/godot python3 godot/browser.py NATIVE_BUILD OUT --template web_nothreads_release.zip
node ../anka-world/tools/play/web/publish.mjs OUT/page PLACE     # a folder of its own, so that nobody's game is disturbed
node ../anka-world/tools/play/web/serve.mjs PLACE
ATUM=../anka-world node godot/tests/browser/try.mjs OUT/page PICTURES
```

To show it on other devices of one's own tailnet: `tailscale serve --bg --https=PORT http://127.0.0.1:PAGE_PORT`. `localhost` works only on the computer that hands the page out. `URL_=` lets the test open such an address.

It takes a finished native build, so both have the same data. It joins the small pieces, stores them no finer than one can see, turns every shader for the simple renderer, puts the pieces of road and the music beside the page, exports and packs with Brotli. All of these tools are Atum World's. Here is only the list of what belongs together.

## What was wrong, and why

- **Too dark:** the simple renderer takes a shader's colour for a finished one, and ours reckon in light. `simple.gd` turns the shaders.
- **Too bright in the sun:** that renderer adds the sun after the tone curve. The page mends it in the shaders the browser gets (`renderer.js`).
- **Black parked cars:** rows of instances without a colour are read as black there.
- **Trees pulled across the road:** the tone that each tree brings was read as its colour, and that is how far it sways. The engine now sends white along (`Simple.pour`). ![Before and after](../records/runs/engines/browser/stretched-and-repaired.webp)
- **Far cars all white:** of four numbers per corner only the first arrived, so nothing was known to be paint. The page mends it (`renderer.js`).
- **Rings on the road toward a low sun,** which the owner saw on 27 December. The road is stored upside down and drawn from both sides, and the step that keeps a surface from shading itself went the wrong way there. `renderer.js` turns it. Trees, wooden poles and walls gained by it too.
- **A flat grey sky and dull sunlit walls, only on a Retina screen:** there the world is kept in a picture that holds nothing brighter than white before the tone curve. `renderer.js` asks for one that does.
- **Black poles, lamp posts and signs:** standard materials that take their colour from a mesh go through `Simple.tinted`.
- **A violet halo under the car:** soft dark prints go through `Simple.shade`.
- **White hills:** more than 16 pictures in one surface. `stack.gd` puts them into arrays.
- **Slow:** thousands of small pieces, drawn one by one. 3,967 became 706.
- **The nearest piece came last:** Godot reads 64 kB of a download per frame unless told otherwise.

- **Frozen for seconds:** Godot makes a shader when a thing is first drawn, and waits. `ahead.js` makes them while the files travel, from the list `browser_programs.json.xz`. Write it again when shaders have changed: a build with `--beside godot/tests/browser/views.gd`, then `TOUR=1 PROGRAMS=FILE`, once with `SIZE=1280,720,1` and once with `SIZE=1470,830,2`, because a dense screen draws in two steps and needs others. Lay each new list beside the page as `programs.json` before the next run. Record a drive last, `KEYS=g SIZE=1470,830,2`, since the order of the last run is the order in which they are made. `missed` and `hurried` should be 0: Safari stands still for each.
- **Black strips on a Retina screen:** the engine set the size of a window that belongs to the page.
- **Silence:** a browser plays each sound by itself unless the game's own mixer is switched on.

## Pictures that a test compares

```sh
VIEWS="…" HOUR=8.08 SIZE=1470,830,2 node godot/tests/browser/try.mjs PAGE PICTURES     # a page built with --beside views.gd
python3 godot/tests/browser/pictures.py PICTURES records/runs/engines/browser/views/HOUR
```

It holds eight views against the full renderer's: how light, how colourful and how rough each of 84 fields is. The views and hours are in [the folder's note](../records/runs/engines/browser/views/README.md), toward the sun and away from it, at the pixels of the owner's screen. All pictures before were taken with the sun behind and at 1280 by 720, and showed none of the four faults above.

## Over a line that breaks

Godot asks once for its game, in one file, and one break meant an error and no game. `pack.mjs` cuts it into pieces of 16 MB now, and `steady.js` goes on with each where it stopped. What comes while one drives had been asked for again from the start (`later.gd`), and `courier.js` fetches it even while the game is busy.

```sh
LINE=4,160,30 KEYS=g node godot/tests/browser/try.mjs PAGE PICTURES 40     # MB a second, ms there and back, cut every so many MB
```

## A new version while somebody plays

`tools/play/web/publish.mjs` in Atum World lays each version into a folder of its own and keeps it for 30 days after a newer one has come. Files that did not change take their room once. A game that is open goes on with its own files. Whoever opens the page gets the newest and fetches only what has changed.

## Trips and leaving

- **Saved** every 5 s, a second after money changes, and when the page goes out of sight. There the browser may only write it down once one comes back, so up to 5 s can be lost by closing the tab.
- **The trip before is kept** as `.old`. At the start the newest that can be read comes back. A private window keeps nothing, and the game says so.
- **Out of sight it stops** and is silent (`interface/away.gd` in Atum World). Another window on top of it does not stop it.
- **`interface/keep.gd` in Atum World** does the saving, for the app too. Trips from before are read as they are, and become the reserve copy.
- `keeping` tests this in the game, `late_road` the curtain, and `node godot/tests/browser/keep.mjs PAGE OUT` a whole trip in Chrome: driven, left, taken elsewhere and opened again.

## Memory

Measured in headless Chrome on the Mac mini at the pixels of the owner's Retina window (`1470 × 830 × 2`), driving on Assist (`KEYS=g`) for 30 s after the curtain opens, with `node godot/tests/browser/memory.mjs`. Process memory is macOS `footprint -p` (physical footprint, not RSS); GL totals wrap every WebGL2 allocation and deletion; WASM reports both allocated linear memory and committed non-zero 4 KB pages.

### Baseline (before reductions)

| Stage | Tab footprint | GPU footprint | Tab + GPU | WASM (alloc / used) | JS heap (used / total) | GL total (tex / rb / buf) | Programs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Game ready (16.7 s) | 1,426 MB | 1,974 MB | 3,400 MB | 495 / 396 MB | 446 / 499 MB | 1,206 MB (1,006 / 56 / 144) | 907 |
| Curtain open (19.4 s) | 1,270 MB | 2,323 MB | 3,593 MB | 495 / 436 MB | 216 / 275 MB | 1,279 MB (1,043 / 56 / 181) | 1,084 |
| Driving +10 s (34.6 s) | 1,544 MB | 2,795 MB | 4,339 MB | 495 / 438 MB | 360 / 421 MB | 1,495 MB (1,208 / 56 / 232) | 1,490 |
| Driving +30 s (53.9 s) | 1,541 MB | 3,083 MB | **4,624 MB** | 495 / 437 MB | 289 / 329 MB | 1,546 MB (1,224 / 56 / 266) | 1,774 |

Where the 4,624 MB went at +30 s:
- **Uncompressed textures (~995 MB in Metal):** 457 MB `RGB8` (padded to 4 bytes/pixel = ~609 MB in Metal) + 386 MB `RGBA8`, zero GPU-compressed textures. Largest groups: 46× `1024×1024` RGB8 (184 MB), 14× `2304×784` RGBA8 standing crowd people (129 MB), 19× `1024×1024` RGBA8 (101 MB), 2× `1024×1024×8` RGB8 wall arrays (64 MB), 2× `1536×2816` RGBA8 far trees (44 MB), 2× `2048×2048` RGBA8 fuel pump faces (43 MB), 2× `4096×1024` RGB8 cloud decks (32 MB).
- **Precompiled unused shaders (~900 MB GPU `tag 14` + ~280 MB unmapped):** `ahead.js` precompiled 2,054 programs in the background (`1,774` alive at +30 s while Godot used only `668`), never detached shaders after linking, and held the 27 MB `programs.json` parsed in JS heap.
- **Empty reflection probe atlas (256 MB GPU):** Godot's default 64-slot reflection atlas allocated 128× `256×256×6` `RGB10_A2` cubemaps (260 MB total with sky) for a single `ReflectionProbe`.
- **Distant streamed sections (266 MB GL buffers + WASM):** `ASK_WITHIN = 2000 m` / `KEEP_WITHIN = 2600 m` kept 133 of 175 sections loaded at +30 s even though visibility cuts off at 590–710 m.
- **Renderer tab overhead (1,541 MB):** 495 MB WASM linear memory (peaked during setup, never shrinks), 139 MB `index.pck` + 22 MB `people.pck` in Emscripten MEMFS, and V8/PartitionAlloc buffers.

### Step 1: GPU-compressed textures (S3TC DXT1/DXT5)

`browser.py` now runs `pictures_pack.gd` during the data build to pre-compress 220 standalone textures (including the 14 standing crowd textures in `people.pck`) to S3TC (`DXT1` 0.5 B/px for opaque, `DXT5` 1 B/px for alpha) with baked mipmaps and `zstd -9`. `Stack.layered()` and `Fronts` preserve compressed formats in `Texture2DArray`s, `Fronts` shares its wall-scan arrays across both sides of the highway, and `scenery.gd` drops the seven standalone terrain copies once `Stack.lean()` packs them.

- **GL textures (+30 s):** 1,224 MB → **592 MB** (−632 MB); Metal `IOAccelerator (graphics)` 1,567 MB → **787 MB** (−780 MB, 50% cut).
- **Load & frames:** game ready 16.7 s → **12.7 s**, curtain open 19.4 s → **14.8 s**, boot freeze 11.4 s → **8.0 s**, driving p95 117 ms → **83 ms**, max frame 2,267 ms → **383 ms**.
- **Wire size note:** pre-packed S3TC + `zstd -9` raises initial download from 89 MB to 114 MB (+25 MB), offset on local/fast links by skipping 220 WebP decodes and CPU mipmap builds; `pictures.py` passes all 8 views (0 colour fields differing).
- **Why total GPU at +30 s fell only to 2,637 MB here:** faster frames let `ahead.js` finish compiling 546 more unused background shader programs by +30 s (`prog` 1,774 → 2,320), temporarily pushing GPU `tag 14` from 900 MB to 1,267 MB (addressed in Step 3).

### Step 2: Shrink reflection probe atlas from 64 slots to 2

Godot's default `reflections/reflection_atlas/reflection_count=64` allocated 128× `256×256×6` `RGB10_A2` cubemaps (256 MB) in WebGL2 for a single `ReflectionProbe` (`surroundings` on the player's car). Setting `reflections/reflection_atlas/reflection_count=2` in `browser.py` keeps the car's probe plus one spare slot:

- **GL cubemaps:** 260 MB (130 cubemaps) → **12 MB** (6 cubemaps, −248 MB). Total tracked GL memory is now **665 MB** (down from 1,546 MB baseline, −57%).
- **Load & frames:** game ready 12.7 s → **11.4 s**, curtain open 14.8 s → **13.7 s**, boot freeze 8.0 s → **7.3 s**, driving p95 83 ms → **67 ms**, max frame 383 ms → **267 ms** (14 frames > 100 ms vs 52 at baseline).
- **Side effect exposed:** running smoothly gave `ahead.js` time to finish compiling all 2,054 background programs (`prog` 2,649 vs 1,774 at baseline), inflating GPU `tag 14` to 1,502 MB and Renderer `tag 14` to 999 MB; faster startup also let 30 concurrent `later.gd` fetches (`together = 30`) pile up and bump WASM one 20% step from 495 MB to 594 MB. Both are fixed next.

### Step 3: Stop `ahead.js` from compiling 1,250+ unused shaders and retaining `programs.json`

Proposed for Atum World as [docs/proposals/ahead-memory.patch](../docs/proposals/ahead-memory.patch) and applied during `browser.py` export when not yet upstream:
- Detach shaders (`gl.detachShader`) right after linking so ANGLE/Metal frees compiled shader ASTs/IR when `deleteShader` runs, and detach Godot's uncompiled shell shaders when a precompiled program is handed over.
- During normal play (not `--tour` recording), precompile the `early` set (`522`) plus the drive-ordered slice (`+280`, total `802` programs instead of all `2,054` tour/alternate-DPR variants). Any rare night/rain/on-foot shader beyond that still compiles on demand.
- Release the parsed 27 MB `programs.json` structures (`plan`, `lines`, `shaders`, `programs`, `listed`, `known`) once precompilation completes, and never retain GLSL `s.words` strings after linking.

- **Tab + GPU (+30 s):** 4,905 MB (Step 2) / 4,624 MB (baseline) → **3,294 MB** (**−1,611 MB** vs Step 2, **−1,330 MB** vs baseline).
- **GPU footprint (+30 s):** 3,083 MB (baseline) → **1,844 MB** (−1,239 MB; GPU `tag 14` dropped 1,502 MB → **463 MB**).
- **Renderer `tag 14` (+30 s):** 999 MB → **474 MB** (−525 MB).
- **Shaders & frames:** `taken: 668, missed: 0, hurried: 0, waited: 0`; driving median **16.8 ms** (60 fps), p95 **50 ms** (was 117 ms at baseline).

### Step 4: Tighter section streaming, crew GLTF sharing, and MEMFS cleanup

- `scenery.gd`: lowered `ASK_WITHIN` 2,000 m → **950 m** and `KEEP_WITHIN` 2,600 m → **1,250 m** (visibility cuts off at 590–710 m), capped concurrent behind-curtain fetches `later.together` 30 → **6**, and freed up to 4 far sections per tick. Loaded sections at +30 s fell from 155 to 99.
- `people.gd`: cached parsed `PackedScene`s during `setup()` so the 12 crew actors (built from 5 unique models) parse each glTF once instead of 2–3×, sharing meshes and animations while keeping per-instance apron materials independent.
- `pacific.gd`: skipped decoding and uploading the four unused legacy sky panoramas (`skyDay`, `skyGold`, `skyMoon`, `skyDusk`) when `native_water` is active.
- `main.gd` + `later.gd`: removed the temporary `/tmp/people-*.pck` from Emscripten MEMFS once `signals.people()` and `beachgoers.setup()` finish loading; `worn.gd` clears CPU mipmaps on `_light` after GPU upload.
- `browser.py`: patched `GodotFS.copy_to_fs` in `index.js` to hand `index.pck` to `FS.createDataFile(..., canOwn=true)` with zero copy instead of `FS.writeFile` (avoiding a 1.125× oversized copy and ~175 MB boot peak).

- **Game ready:** Tab + GPU 3,400 MB (baseline) / 2,594 MB (Step 3) → **2,315 MB** (Tab 1,110 MB, GPU 1,205 MB; WASM used 396 → **310 MB**).
- **Driving +30 s:** Tab + GPU 3,294 MB (Step 3) → **3,180 MB** (Tab 1,355 MB, GPU 1,825 MB; GL total 669 → **627 MB**, Metal `IOAccelerator` 799 → **748 MB**, WASM used 436 → **385 MB**).

### Step 5: Split read-once startup data into `boot.pck`, deduplicate car setup, and drop setup JSON

- `browser.py` + [shell-bootpack.patch](../docs/proposals/shell-bootpack.patch) + [pack-bootpack.patch](../docs/proposals/pack-bootpack.patch) + `main.gd`: packs 198 confirmed read-once startup files (~127 MB: car/cabin GLBs, trees, boulders, walls, forecourt, drivers, crew + default avatar `people-pf`, terrain/interior textures, `pacific.bin`, `footing.bin`, setup JSONs; keeping lazily read `sounds.bin` and alternate avatar `people-pm` in `index.pck`) into `boot.pck`, preloads it in parallel, mounts it at startup, and truncates + unlinks `/boot.pck` from Emscripten MEMFS right after the initial `sync_world()`.
- `lot_cars.gd`: caches `Car.sheet_of(folder)` by folder in `place()` and `beside()` (6 parses instead of ~483).
- `scenery.gd`: shares `Car.kept("res://data/cars/model_y").instantiate()` in `dress()` instead of re-parsing `body.glb.bin` a second time, drops `world.parts` after building `tiles`, and tightens `ASK_WITHIN` 950 → **760 m** / `KEEP_WITHIN` 1,250 → **960 m** (still strictly outside the 590–710 m visibility ring).
- `road.gd`, `lot.gd`, `bodywork.gd`, `later.gd`: unpacks `route.json` `samples` into packed float/byte arrays and drops raw `walls`/`posts`/`samples` JSON arrays on Compatibility; clears `_meshes`/`things`/`stalls` in `lot.gd` after `setup()`; frees GLB `bytes` and LOD `kept` arrays before `generate_scene()` in `bodywork.gd`; truncates temporary parcel `.pck` files before `remove_absolute()` in `later.gd`.
- `ahead.js` ([ahead-memory.patch](../docs/proposals/ahead-memory.patch)): sets `EXTRA = 240` and deletes unclaimed precompiled programs 22 s after `seen()`.

- **Game ready:** Tab 1,079 MB + GPU 1,288 MB = **2,367 MB** (WASM **343.5 / 275.1 MB** — down two Emscripten steps from 494.8 MB).
- **Driving +30 s (pre-GC):** Tab 1,046 MB + GPU 1,710 MB = **2,756 MB** (**−1,868 MB / −40.4%** vs 4,624 MB baseline; Tab −32.1%, GPU −44.5%; WASM **412.3 / 347.2 MB**; GL **617.9 MB** [−60.0%]).
- **Driving +30 s (post-GC):** Tab 982 MB + GPU 1,727 MB = **2,709 MB** (**−1,915 MB / −41.4%** vs baseline; JS heap **79.1 / 82.4 MB**).

### Summary across steps (`SIZE=1470,830,2`, `KEYS=g`, 30 s drive)

| Step | Tab (+30 s) | GPU (+30 s) | Tab + GPU (+30 s) | WASM (alloc / used) | GL total (tex / rb / buf) | Programs (live / used / drawn) | Can alter pixels? |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Baseline (`a11decdf`) | 1,541 MB | 3,083 MB | **4,624 MB** | 495 / 437 MB | 1,546 MB (1,224 / 56 / 266) | 1,774 | — |
| 1. S3TC textures (`5dc650e0`) | 1,761 MB | 2,637 MB | 4,398 MB | 495 / 436 MB | 917 MB (592 / 56 / 269) | 2,320 | **Yes** (DXT1/DXT5 + 1 resize) |
| 2. Reflection atlas = 2 (`e0584d97`) | 2,031 MB | 2,874 MB | 4,905 MB | 594 / 451 MB | 665 MB (343 / 56 / 266) | 2,649 | **Edge case** (only if >2 probes) |
| 3. `ahead.js` cap + detach (`7cf98213`) | 1,450 MB | 1,844 MB | 3,294 MB | 495 / 436 MB | 669 MB (343 / 56 / 270) | 1,533 | No |
| 4. Stream radius + crew + MEMFS (`9a261940`) | 1,355 MB | 1,825 MB | 3,180 MB | 495 / 385 MB | 627 MB (339 / 56 / 233) | 1,464 | **Edge case** (fast teleport/slow net) |
| 5. `boot.pck` + WASM dedup (pre-GC) | 1,046 MB | 1,710 MB | **2,756 MB** | 412 / 347 MB | 618 MB (339 / 56 / 223) | 1,328 / 667 / 404 | **Edge case** (radius 760/960 m) |
| 5. `boot.pck` + WASM dedup (post-GC) | 982 MB | 1,727 MB | **2,709 MB** | 412 / 347 MB | 619 MB (339 / 56 / 224) | 1,328 / 667 / 404 | Same as above |

### Five largest remaining consumers (at +30 s post-GC, 2,709 MB total)

1. **Compiled WebGL2/Metal shader programs (~1,065 MB total):** GPU `tag 14` (413 MB) + GPU `Owned physical footprint (unmapped)` Metal shader pipeline library (280 MB) + Renderer `tag 14` client-side program metadata (372 MB). `memory.mjs` measured 667 programs linked by Godot, of which only **404** ever issued a draw call — the remaining ~263 are Godot GLES3's eager unused base/instancing/depth specializations (~300–400 MB recoverable upstream in Godot or by lazy specialization).
2. **GPU textures, renderbuffers & vertex buffers (`IOAccelerator (graphics)` = 715 MB; 618 MB WebGL tracked):** 339 MB textures (156 MB S3TC DXT1/DXT5, 32 MB 4096×4096 shadow atlas, 64 MB full/half-res screen targets, 50 MB remaining uncompressed RGB8/RGBA8 such as `ground-survey.webp` 3241×941 and 1024×3072 RGBA8), 56 MB 4× MSAA renderbuffers, and 223 MB vertex/index buffers (`9,781` buffers).
3. **WASM linear memory + V8/WASM JIT (`Renderer tag 16` = 648 MB pre-GC / ~580 MB post-GC):** 412.3 MB allocated WASM linear memory (347 MB used, only 3.4 MB over the 343.5 MB Emscripten tier) + ~135 MB WASM ARM64 JIT code + ~80 MB JS heap.
4. **Chrome Retina compositor / swapchain surfaces (273 MB in GPU process):** `Owned physical footprint (unmapped) (graphics)` (159 MB) + `IOSurface` (114 MB) at the 2940×1653 (`2×`) backing resolution.
5. **Permanent MEMFS + runtime assets (~30 MB `index.pck` + ~38 MB `index.wasm`):** kept in the renderer process for lazy reads (`sounds.bin`, `people-pm`, scripts, shaders).

### Changes that can alter pixels & how to switch each off

- **S3TC texture compression + 1 resize (`e6023a81`, `5dc650e0`, saves ~632 MB GL / ~780 MB Metal VRAM):** `pictures_pack.gd` compresses 220 textures to DXT1/DXT5 and resizes `coast_sand_04_diff.webp.bin` from 768×768 to 1024×1024 (matching the `Texture2DArray` terrain stack). All 8 reference views at `HOUR=8.08` and `HOUR=15.5` passed `pictures.py` (0 colour fields differing). To switch off: comment out the `pictures_pack.gd` `run(...)` call in `godot/browser.py` (`data()`) and rebuild with `--only data` and `--only page`.
- **Reflection probe atlas count (`e0584d97`, saves 248 MB GL cubemaps):** sets `reflections/reflection_atlas/reflection_count=2` in `godot/browser.py` (`shaders()`). Zero pixel difference today because only one `ReflectionProbe` (`surroundings`) exists; would only affect a scene with >2 active probes. To switch off: remove `reflections/reflection_atlas/reflection_count=2\n` in `godot/browser.py` (`shaders()`).
- **Section streaming radius (`9a261940` + Step 5, saves ~43 MB GL buffers + ~50 MB WASM):** lowered `ASK_WITHIN` 2000 → 760 m and `KEEP_WITHIN` 2600 → 960 m in `godot/malibu/scenery.gd`. Visibility cuts off at 590–710 m so normal driving is identical, but on a very slow connection or fast jump a section between 590–760 m could arrive slightly later. To switch off: restore `ASK_WITHIN := 2000.0` and `KEEP_WITHIN := 2600.0` in `godot/malibu/scenery.gd`.

### Measured vs assumed & optional visual trade-offs left to the owner

- **Measured:** macOS `footprint -p` (Renderer + GPU), WebGL2 allocations/deletions, WASM alloc/used pages, JS heap, `pictures.py` on Step 1 at `HOUR=8.08` and `15.5` (`1470×830×2`).
- **Not yet verified here:** M2 MacBook Air 16 GB hardware itself (measured on M-series Mac mini 8 GB), Safari/WebKit, Firefox, slow-line (`LINE=4,160,30`) on Step 5, drives longer than 30 s, and frame timing of Step 5 on an idle machine (Step 5's last `memory.mjs` run overlapped with a concurrent `godot/build.mjs`, though an earlier quiet Step 5 run measured 33.3 ms median / 50.1 ms p95).
- **Optional visual trade-offs NOT taken (left to the owner):** halving the shadow atlas 4096×4096 → 2048×2048 (−24 MB GPU), resizing `ground-survey.webp` 3241×941 → 3240×940 so it fits S3TC 4×4 blocks (−10 MB GPU), or reducing MSAA/Retina backing scale (affects 273 MB swapchain + 93 MB screen/MSAA buffers).

## Still open

- [What a review of the whole game found](review-browser.md), in order.
- About 10 s at the start in which nothing moves, while the game sets up all it has. The page says so. It was 12.
- Firefox draws the right picture at 3 to 15 frames a second in a test without a window. Not looked into.
- `scenery.gd` leaves out the landscape, some plants, the beach and the café's own light in this renderer. No glow, so there is less haze around a low sun.
- Not looked at: touch, Safari itself, Windows, phones, drives longer than a minute.
- Nobody but the owner can open it. Where it is handed out to others is not decided.
