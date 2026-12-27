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

`godot/tests/browser/memory.mjs PAGE OUT 30` opens the page in Chrome at the owner's pixels (1470 by 830, twice as dense), drives for 30 s and says what the tab and the graphics process take (`footprint`, macOS), and what lies in pictures, shapes and shaders.
Measured on the Mac mini, 27 December 2026, MB of tab and graphics together after 30 s of driving:

| | All | Pictures and shapes on the card |
| --- | ---: | ---: |
| Before | 4,624 | 1,546 |
| Pictures packed for the graphics card (`pictures_pack.gd`, S3TC): 220 of them take a half or a quarter | 4,398 | 917 |
| Room for 2 mirrored surroundings instead of 64 (`reflection_count`): there is one | 4,905 | 665 |
| Shaders that nobody asked for are let go (`ahead.js`) | 3,294 | 669 |
| Stretches within 760 m instead of 2,000. One sees 590 to 710. People are read once each, the pack of files is not copied | 3,180 | 627 |
| What is read once at the start has a pack of its own, `boot.pck`, and goes when it has been read | **2,756** | 618 |

The third row rose because smoother frames left time to make more shaders ahead, which the fourth then took away.

Thirteen views, sky, street, café, room, beach and pier, were laid beside the page before at full size. The two pictures of clouds came out in shreds and stay as they were; the comparison by numbers (`pictures.py`) had not seen it. No other difference was found.

What it costs: the first download is 26 MB larger, 115 instead of 89, since packed pictures are larger files. A graphics card that does not know S3TC, as in phones, gets them unpacked as before.

What is left: shaders about 1,065 MB (667 made, 404 drawn with), pictures and shapes 715, the game's own memory and its code 648, the window's own surfaces 273.

**Do not measure by a morning's drive alone.** `TOUR=evening` in `try.mjs`, with a page built with `--beside views.gd`, drives for 45 s and then brings dusk, night, rain by night, rain by day, from behind, and a walk at the café.

CPU profiling (`PROFILE=1 GL=1`) of the dusk–night–rain window (38 s) on `feat/less-memory` confirmed that Chrome's `primed`/`again` pre-compile-and-delete pass did **not** avoid relink stalls: `gl.linkProgram -> getProgramParameter` alone spent **21.4 s** across 458 relinked programs (avg 46.7 ms each, single call up to 3.26 s), while no GDScript routine exceeded 100 ms. `ahead.js` now removes `primed`/`again`, filters the v2 `programs.json` by active screen density (`dpr <= 1` vs `dpr > 1`), keeps unmade occasions in compact typed arrays, and compiles each occasion (`dark`, `rain`, `foot`, `foot_dark`, `foot_rain`) on demand via `atumAhead.soon()`, dropping unclaimed programs when an occasion ends via `atumAhead.over()`. The game-side coordinator lives in `addons/anka_world/display/ahead.gd` (holding only sky state — never delaying player view changes — with a 20 s limit), while Malibu supplies only its table. Spreading `visitors.set_down`, `gathering.set_down`, `crossers.prepare`, and `beachgoers.setup` across frames (~10 ms budget when `gently` is set) removed the ~410 ms morning stall when `people.pck` arrived.

Measured on the Mac mini after merging `#103` (70 mph highway, no crossings), longest stop and total ms in frames over 100 ms:

| Stage (`TOUR=evening`, `1470×830@2x`) | Before (`feat/less-memory`, `PROFILE=1 GL=1` / lead uninstrumented) | After (`feat/no-pause`, `2x` / `1x`) |
| --- | --- | --- |
| Start (`game is there` / curtain opens) | 10 s / 14 s | **10 s / 13 s** (`1x`: 10 s / 12 s) |
| Morning's drive (45 s) | 588 ms (3,761 ms >100) | **229 ms** (977 ms >100) / `1x`: **150 ms** (150 ms >100) |
| Dusk | 4,174 ms / 5,700 ms (7,481 ms >100) | **130 ms** (574 ms >100) / `1x`: **304 ms** (1,741 ms >100) |
| Night | 5,817 ms / 5,000 ms (9,169 ms >100) | **503 ms** (1,453 ms >100) / `1x`: **1,280 ms** (1,441 ms >100) — single first-draw PSO/FBO frame (`waited: 0, hurried: 0`) |
| Rain by night | 8,604 ms / 1,800 ms (8,604 ms >100) | **381 ms** (1,079 ms >100) / `1x`: **227 ms** (1,010 ms >100) |
| Rain by day | 4,060 ms (5,235 ms >100) | **116 ms** (116 ms >100) / `1x`: **90 ms** (0 ms >100) |
| From behind | 1,858 ms (3,783 ms >100) | **69 ms** (0 ms >100) / `1x`: **78 ms** (0 ms >100) |
| On foot at the café | 1,953 ms (4,926 ms >100) | **97 ms** (0 ms >100) / `1x`: **174 ms** (323 ms >100) |

The list of shaders was recorded anew on 28 December with engine #93 (1,845 programs), whose leaves and far cars have others. The same tour at `2x` with it: morning 160 ms, dusk 143, night 823, rain by night 207, rain by day 132, behind 66, on foot 91; `waited` 0, `hurried` 1, `missed` 21. Night has the longest stop left. A list laid beside the page by hand must have its length in `pieces.js` as well, or the page asks for it again without end ("The connection broke").
| Shaders (`ahead / taken / waited / hurried / missed / again`) | `522 / 663 / 0 / 6 / 9 / 458` | **`520 / 1,290 / 0 / 0 / 2 / 0`** (`1x`: `436 / 939 / 0 / 0 / 2 / 0`) |

Memory check (`memory.mjs`, `SIZE=1470,830,2`, `KEYS=g`, 30 s morning drive, with panels and `8a04a39f` unpacked clouds/guide photos): **2,907 MB** pre-GC (Tab 1,117 + GPU 1,790) / **2,882 MB** post-GC (Tab 1,089 + GPU 1,793; WASM 494.8/451.4 MB, JS 96.1/99.5 MB, GL 647.6 MB, `655` linked / `396` drawn, `waited: 0, hurried: 0, missed: 1`, `Errors: none`). Compared on the same pre-`#103` build against `feat/less-memory` (3,405 MB pre-GC / 2,986 MB post-GC), `feat/no-pause` kept memory slightly lower while eliminating multi-second evening shader stalls.

In Safari's engine (`BROWSER=webkit`, `SIZE=1470,830,2`, `KEYS=g` 30 s): starts in 10 s / curtain opens 14 s, 32–34 ms median frame at 70 mph, `taken: 653, waited: 0, hurried: 0, missed: 1`, `PASS browser`.

## Still open

- [What a review of the whole game found](review-browser.md), in order.
- About 10 s at the start in which nothing moves, while the game sets up all it has. The page says so. It was 12.
- Firefox draws the right picture at 3 to 15 frames a second in a test without a window. Not looked into.
- `scenery.gd` leaves out the landscape, some plants, the beach and the café's own light in this renderer. No glow, so there is less haze around a low sun.
- Not looked at: touch, Safari itself, Windows, phones, drives longer than a minute.
- Nobody but the owner can open it. Where it is handed out to others is not decided.
