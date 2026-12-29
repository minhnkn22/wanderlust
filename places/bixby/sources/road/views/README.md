# Highway 1 in a browser: plants and the road's edge

One stretch of the road as the story's page shows it, without the story, to see and to count what plants and a verge cost in Chrome.
First on the Bixby stretch (5.8 km). Whatever is here works by data: a second stretch needs its `growth.bin` and one run of `sources/rebuild.sh STRETCH verge`.

| File | Does |
| --- | --- |
| `road_look.gd`, `road_look.tscn` | The viewer: `data/place.json`, `data/road.json` and one stretch on the engine's road, as `story.gd` mounts it in a browser. `atumLook.show(view, hour)` for a picture, `atumLook.drive("", 55)` for a drive along the highway's lane with every frame counted and what is drawn every 50 m |
| `views.json` | Where the eye stands, by stretch |
| `road_page.sh` | The page: export for the web, pictures of the plants and stones packed for the graphics card (`pictures_pack.gd`, the far atlas at half size), as the story's page has to do it |
| `road_chrome.mjs` | Chrome on the Mac mini, 1280 by 720: the views, then the drive |
| `pair.py` | A photograph beside the game's picture from the same spot |

```sh
ATUM=... WORK=... GODOT=... TEMPLATE=.../web_nothreads_release.zip SCANS=.../game/assets/scans ATLAS=768:1280 sh road_page.sh
ATUM=... QUERY='?stretch=bixby&declination=22' node road_chrome.mjs $WORK/roadpage OUT lookout,verge,cut,rail 15.25 55
```

In the address: `plants=0` none, `verge=0` no roadside, `stones=0` no rock at the cut banks, `lean=0` the plants as on a desktop, `plan={...}` words laid over `look.plants`.

## What was added, and where it comes from

1. **Plants.** `data/place.json` says under `look.plants` what `onward/road.gd` plants out of each stretch's `growth.bin` (the laser's trees, each where it stands, and a bush for every cell of scrub): the folder `res://assets/plants/big_sur`, the same as Fort Point's, so one parcel serves both. `story.gd` hands it on (`_road_look`) and lays `look.plants_web` over it in a browser.
2. **The road's edge.** Atum World's new `tools/streets/roadside.py` writes `roadside.json` for a stretch from its lanes, the ground as the game has it (`town/land.bin`) and the rules in `sources/road/roadside.json`; `streets/roadside.gd` lays it, and `story.gd` calls `Roadside.along(road)` where `look.roadside` is told. A verge of gravel (the scan `gravel_road` that the dirt roads use already, tinted) and tufts of grass on both sides, steel rails on wooden posts where the ground lies 4 m below the road within 9 m, delineators spaced by the curve's radius, stones of the engine's `boulders` at the foot of cut banks. No traffic lights.

Reused: the engine's thickets and growth, its packed plants, its stones, the scan of gravel. New in the engine, for any country road: `roadside.py`, `roadside.gd`, the word `variants` of `grove.gd`. Looked at and left: `vegetation/cover.gd` (needs the environment field and two extra views from above every 20 m of travel: too dear in a browser for a strip of 2 m) and `planting/lawn.gd` (a mown lawn on level ground by a map). OpenStreetMap has no guard rail on these stretches (fences, gates and walls only) and no survey of them is at hand, so rails stand by rule: **I**, a guess at Caltrans' practice.

## What the numbers say (Chrome on the Mac mini, 1280 by 720, dpr 1)

The viewer's own ground is not Neon's compressed one, so only differences count. `video_mb` is Godot's count of graphics memory.

Final state (`f`), sun of 1 June at 15.25 h, against the same page with `plants=0&verge=0`:

| View | Draws before | Draws now | More | Graphics memory before | Now | More |
| --- | --- | --- | --- | --- | --- | --- |
| `lookout` | 595 | 671 | +76 | 548.7 MB | 581.2 MB | +32.5 |
| `sights` | 753 | 851 | +98 | 550.2 | 583.9 | +33.7 |
| `verge` | 286 | 438 | +152 | 547.7 | 581.3 | +33.6 |
| `cut` | 294 | 406 | +112 | 549.2 | 581.3 | +32.1 |
| `rail` | 510 | 655 | +145 | 549.1 | 582.0 | +32.9 |

The drive, 5,781 m at 55 mph, some 13,950 frames, the first second left out:

| | Before | Now | Allowed |
| --- | --- | --- | --- |
| Median frame | 16.7 ms | 16.7 ms | 16.7 |
| 99 of 100 frames within | 16.7 ms | 18.1 ms | |
| Worst frame, frames over 50 ms | 141.3 ms, 9 | 49.8 ms, 0 | none over 50 |
| Graphics memory at its highest | 550.2 MB | 586.1 MB | +60 |
| More draws at the same place, every 50 m | | +161 at most (100 m in), +110 in the middle, +39 at least | +200 |
| The shared parcel, packed | | plants 15 MB, stones 6.3 MB | 25 MB |

The two drives were on different builds of the page, so their frames over 50 ms say little about each other: both are joins and loading, not the plants.
A stretch brings 4 to 6 MB of `growth.bin` and some 200 KB of `roadside.json` more than before.

How it got there, each step measured on the four views:

| Step | Draws more | Memory more |
| --- | --- | --- |
| Plants as on a desktop (19 variants of 7 kinds) | +183 to +270 | +24 to +25 MB |
| Scrub in squares of 96 m, not 48 | 30 to 50 fewer | |
| No ferns | 10 fewer (not taken: they stay) | 1.5 MB less |
| No shade from far trees | 9 to 18 fewer (not taken) | |
| Trees to 1,600 m in squares of 384 m (the ground ends at 1,600 m in a browser) | 60 to 150 fewer, with the scrub's squares | |
| One variant of each bush and fern (`variants`, new in the engine) | 10 to 21 fewer | |
| One variant of each tree, not two | 20 to 30 fewer | 2.3 MB less |
| The roadside, first try | +51 | +14 MB |
| Its corners kept once, strips in broader squares, stones in squares of 96 m | +30 | +12 MB |
| of which the stones at cut banks | 16 to 19 | 7.1 MB |

Every variant of a kind is a mesh of its own near, farther and as shade, with leaves and wood each. That, not the number of plants, is what plants cost in a browser.

## Beside photographs

Photographs are from Wikimedia Commons, looked at and measured, not kept in Git (the second shows a car). The sheets lie in the scratch folder.

| Photograph | By, licence | Where and when | Used for |
| --- | --- | --- | --- |
| `File:Highway 1 at Bixby Creek Bridge.jpg` | MyHoofHearted, CC BY-SA 4.0 | The lookout at the bridge's north end, 1 June 2016, 16:22. No coordinates in the file: the spot is found from the bridge, which fills 21 degrees of the picture's 63 (**I**) | View `lookout`: the eye at the edge of the level ground there, sun of that day and hour |
| `File:Bixby Creek Bridge - Flickr - S. Rae.jpg` | S. Rae, CC BY 2.0 | The same lookout, 21 June 2012, 14:37 | What the scrub on the hill looks like near by |
| `File:Cruising on Highway 1 (44694961065).jpg` | Pedro Szekely, CC BY-SA 2.0 | Highway 1 in Big Sur, 7 October 2018. Its coordinates are those of three other pictures: the spot is not known | What a verge of this road is: tan dirt, dry grass, a white edge line, delineators. Beside views `cut` and `verge` as the kind of thing, not the place |

`~/Wanderlust-native/work/hw/pair_lookout.jpg`: the photograph of 1 June 2016 beside view `lookout` now and before. The bridge, the cove, the cliff and the field behind stand where they do in the photograph.
`~/Wanderlust-native/work/hw/pair_verge.jpg`: the photograph of a verge beside views `cut` and `rail`.

By numbers, sRGB medians of patches in the photographs: the dirt beside the road 150 118 89 (1 June, afternoon sun) and 180 156 108 (October, low sun); dry grass at the verge 121 94 46 and 110 92 44; the scrub on the hill 60 63 54 in the afternoon and 108 118 100 at midday; near scrub 59 56 34. The verge's tint brings the scan of gravel (linear mean 0.193 0.099 0.051, a red gravel) to the tan between the two dirts.

## Still wrong or missing

- **The green.** The scrub is a bright yellow green where both photographs have a dark olive, and the trees are too light: item 3, by numbers as with the bridge's steel.
- **The scrub's cover.** On the hill behind the bridge bushes stand as dots on pale ground where the photographs show closed cover. `growth.bin` has no bush there: the plan's `green` and `fill` leave the cells empty, and the ground's own picture is grey green. It wants the plan's numbers looked at on this hill, then all stretches made anew.
- **At the lookout** the photograph has knee-high plants and a dirt path; the game has bushes of 1 to 1.5 m, so the eye stands at the edge of the level ground and looks past them.
- **The cut bank** south of the bridge is orange earth in the photograph and grey rock here. The stones at the banks' feet are few and small (649 on 5.8 km) and cost 7 MB and 17 draws: `"stones"` in `look.roadside` can go until the banks themselves are done.
- **Rails** stand by the drop alone (21 on this stretch, 1,005 posts). The photographs show one south of the bridge on the sea side, where the rule puts one too; the others are unchecked. Their ends run into the ground, which Caltrans no longer builds.
- **The ground beyond the rail** is white where the aerial photograph has a bright shoulder.
- **The sea** is turquoise where the photograph is a deep blue green, the bridge's concrete too yellow, the far ground blurred. Not part of this step.
- **Delineators** have no reflector that answers headlights at night.
- **Not measured:** the story's own page with Neon's compressed ground (footprint), a MacBook Air, the other 14 stretches, night.

## Second step: tones by numbers · 28 December 2026

Game `feat/highway-alive`, Atum World `081a2c41`. Same page, same views, same sun. Nothing here adds a draw or a picture: all of it is numbers in `game/data/place.json`, which the engine's ground, plants and sea now take.

Medians of patches (sRGB) in the photograph of 1 June 2016 and in view `lookout`:

| Patch | Photograph | Before | Now |
| --- | --- | --- | --- |
| Scrub on the hill behind the bridge | 66 69 57 | 126 130 94 | 68 72 61 |
| Sunlit cliff | 143 130 101 | 176 163 149 | 141 122 94 |
| Deep sea | 71 87 108 | 108 160 148 | 74 98 101 |
| Sea near the shore | 63 71 64 | 104 155 144 | 60 80 86 |
| The field | 203 169 120 | 199 185 171 | 202 182 158 |
| Sand of the beach | 212 206 182 | 187 180 170 | 168 156 137 |
| Sky | 146 176 223 | 115 153 190 | 113 151 190 |

Sand and sky say that the photograph is exposed 1.4 to 1.8 times brighter than the game; the tones were set so that the dark things agree as they stand, since a telephone's picture also deepens its darks. I.

What was wrong, and which word sets it right:

- **Green ground** was four times too bright. The aerial photograph looks down on lit crowns through haze; the ground's picture has green ground at 0.09 0.11 0.06 of all light. `look.ground.green` multiplies it. The bushes took their tone from the same picture: `look.plants.near.tone`, `far.tone` (trees), `close.tone` (ferns).
- **Cover on the hill.** `growth.bin` has a bush in 8 of 10 green cells on that hill: nothing was missing but the tone. Bushes stood as bright dots on pale ground; they now differ little from it. At middle distance a pattern of dots is still seen.
- **Dry ground** was grey and blue: `look.ground.dry`. `brightest` caps the ground at what dry sand reflects.
- **Cliffs** were half a fixed grey stone: `look.ground.stone` is this coast's tan.
- **The sea**: `fades`, `deep`, `sand` in `sea`, as the Golden Gate has them for its bay. The surf was broad because pale sand under shallow water was as bright in the aerial photograph as foam: `white` says where white begins.
- **The bridge's concrete**: its hue was within a few hundredths of the photograph's, but it was half as bright against the sand: `look.concrete`.
- **The pale band beside the road** was not the shoulder's gravel (`look.dirt` now takes that from the data all the same) but the ground's picture: `colour.json` takes 6 m beside the lanes out of the aerial photograph and fills them from beyond, pale. The verge's gravel is whole for 2.2 m and thins out to 5 m (`sources/road/roadside.json`), with half as many tufts on a square metre.
- **Stones at the banks** are out (`stones` gone from `look.roadside`): 7 MB and 17 draws less.

Against the same page with `plants=0&verge=0`:

| View | Draws before | Now | Graphics memory before | Now |
| --- | --- | --- | --- | --- |
| `lookout` | 595 | 671 | 548.7 MB | 574.6 MB |
| `sights` | 753 | 851 | 550.2 | 577.3 |
| `verge` | 286 | 418 | 547.7 | 574.7 |
| `cut` | 294 | 402 | 549.2 | 574.7 |
| `rail` | 510 | 648 | 549.1 | 575.4 |

The drive at 55 mph, 5,781 m: median 16.7 ms, 99 of 100 frames within 18.1 ms, none over 50 ms (worst 49.8), 579.6 MB at its highest against 550.2 (+29.4), 970 draws at most against 866. The run before this one, with the same plants, had one frame of 66.4 ms, and the page without plants one of 82.4 ms in the same turn: joins, which differ from run to run.

Pairs, in the scratch folder: `pair2_lookout.jpg` (now, and before the tones), `pair2_verge.jpg`.

Still wrong:

- The cut above the bridge's north end is orange earth in the photograph and tan rock with scrub here. The ground's picture has no orange there; it wants a kind of ground of its own for fresh cuts.
- The cliffs have less contrast than in the photograph, and the far hills are bluer.
- The field is the photograph's brightness but greyer: 202 182 158 against 203 169 120. More `dry` would turn the beach yellow.
- The surf is still broader than on that day.
- The bush at the eye in `lookout` has pale leaves a hand long; the photograph has knee-high plants and a dirt path there (next step).
- Tufts are thin on the broader verge, and the verge is one even brown.
- Fort Point takes the same words in its own `place.json`, and has none yet: its photographs have to be measured in the same way.
- Not measured: the story's own page (footprint), a MacBook Air, the other stretches, night, rain.

## Third step: all 15 stretches in the story's own page · 28 December 2026

Game `feat/highway-alive`, Atum World `aabb2c1d`. The page is `tools/story_web.py`'s, with all 15 stretches, in Chrome at 1280 by 720, dpr 1, 2 p.m.; `tools/road_memory.mjs` drives it.

What every stretch has now: `roadside.json` (made by `tools.streets.roadside` from its lanes and ground with `sources/road/roadside.json`, in Git beside its houses), and its `growth.bin` from the store. `story_web.py` lays both beside the packed stretch and names them in `manifest.json`; they are not part of the stretch's cache key, so a new roadside does not pack a stretch again. The plants of `res://assets/plants/big_sur` travel as a parcel of the scene `big_sur` (15.6 MB, 8.3 MB on the wire).

Two faults that only the story's page showed, both mended:

- The browser's squares of trees were 384 m wide, the stretches' middles lie 192 m apart: at every join the trees stayed where they were (`Plants cannot move by ...`, 20 errors). They are 192 m now, and `tests/roadside.gd` checks every square against every pair of stretches.
- A stretch that streams in piece by piece came with its ground only: no plants, no floor of the forest, no roadside. Only the stretch one began on had them. Atum World `aabb2c1d` fetches them after the ground (`onward/road.gd`, `streets/roadside.gd`, checked by `tests/anka_browser.gd`).

`sheet15.jpg`: two views from the driver's seat (1.15 m over the lane, 0.3 and 0.7 along each stretch, `drive_views.py` writes them into `views.json`), south to north. `lucia a` stands inside the car: the car was set down on the eye there.

The road at 110 mph from Plaskett to Bixby (`--mode full-road --speed 110`), with plants and roadside against the same page without (`--bare`); both runs without an error, never more than two stretches, all 14 joins crossed. Footprint in MB as `footprint` tells it, at the end of each stretch:

| Stretch | Graphics with | without | Tab and graphics with | without | Draws with | without | Median frame ms with | without | Worst ms with | without |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| pacific_valley | 1140 | 1090 | 2190 | 2027 | 1305 | 1064 | 33.3 | 16.7 | 467 | 50 |
| kirk_creek | 1141 | 1094 | 2232 | 2146 | 1242 | 1175 | 16.7 | 16.7 | 633 | 67 |
| lucia | 1042 | 1009 | 2152 | 2052 | 961 | 909 | 16.7 | 16.7 | 633 | 50 |
| gamboa | 1082 | 1033 | 2186 | 2070 | 1365 | 1104 | 16.7 | 16.7 | 517 | 83 |
| big_creek | 1198 | 1140 | 2285 | 2186 | 1746 | 1329 | 33.3 | 16.7 | 533 | 50 |
| esalen | 1162 | 1109 | 2322 | 2189 | 1370 | 1074 | 16.7 | 16.7 | 450 | 83 |
| mcway | 1214 | 1154 | 2349 | 2178 | 1716 | 1225 | 33.3 | 16.7 | 500 | 83 |
| partington | 1255 | 1204 | 2408 | 2254 | 1987 | 1555 | 33.3 | 16.7 | 783 | 483 |
| nepenthe | 1214 | 1151 | 2390 | 2299 | 1366 | 1105 | 16.7 | 16.7 | 733 | 83 |
| big_sur | 1179 | 1125 | 2361 | 2230 | 1823 | 1424 | 16.7 | 16.7 | 583 | 267 |
| molera | 1129 | 1097 | 2299 | 2246 | 1564 | 1136 | 16.7 | 16.7 | 450 | 83 |
| point_sur | 1277 | 1209 | 2476 | 2314 | 1650 | 1341 | 33.3 | 16.7 | 517 | 267 |
| little_sur | 1220 | 1154 | 2399 | 2253 | 1541 | 1161 | 33.3 | 16.7 | 550 | 33 |
| bixby | 1153 | 1095 | 2332 | 2216 | 1094 | 1007 | 16.7 | 16.7 | 433 | 33 |

**The budget is not met in this page.** Graphics memory is 32 to 68 MB over (two stretches over 60), draws 52 to 491 over (ten stretches over 200), the median frame is 33 ms on six stretches, and on every stretch one frame of 0.4 to 0.8 s falls where the next stretch's plants and roadside arrive (12 to 31 frames over 50 ms a stretch, against 0 to 3 without). The 55 mph numbers of the first step were of one stretch in the viewer page, where nothing streams in. What costs: the survey is opened, the roadside laid and the squares grown anew on the main thread in one frame; and two stretches' trees to 1,600 m in squares of 192 m are many draws.

On the wire for each stretch, MB (of which plants and roadside): bixby 34.2 (4.2), little_sur 36.8 (4.5), point_sur 56.6 (6.2), molera 53.0 (7.6), big_sur 76.9 (11.2), nepenthe 56.8 (6.1), partington 54.3 (7.1), mcway 50.2 (7.4), esalen 44.9 (5.6), big_creek 50.8 (6.0), gamboa 40.2 (4.8), lucia 31.5 (3.3), kirk_creek 54.7 (6.8), pacific_valley 30.9 (4.0), plaskett 38.4 (4.5).

### Fourth step: arrival in pieces, a sparse survey, far trees in fewer draws (28 December 2026)

Atum World `7bc0ea85`. The same page and drive as the third step: all 15 stretches, Chrome, 110 mph, device pixel ratio 1, at most two stretches at once, 14 joins crossed, no errors. `tools/road_memory.mjs --mode full-road --speed 110`, and with `--bare` for the page without plants and roadside (`--bare plants` or `--bare roadside` leaves one of them out).

| Stretch | Graphics MB, with | without | Tab and graphics MB, with | without | Draws, with | without | Median ms, with | without | Worst frame ms, with | without | Frames over 100 ms, with |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| pacific_valley | 1147 | 1088 | 2198 | 2074 | 823 | 739 | 16.7 | 16.7 | 50 | 100 | 0 |
| kirk_creek | 1133 | 1098 | 2343 | 2179 | 788 | 785 | 16.7 | 16.7 | 83 | 67 | 0 |
| lucia | 1037 | 1025 | 2217 | 2102 | 547 | 563 | 16.7 | 16.7 | 67 | 50 | 0 |
| gamboa | 1076 | 1042 | 2235 | 2108 | 796 | 792 | 16.7 | 16.7 | 133 | 83 | 1 |
| big_creek | 1216 | 1151 | 2392 | 2178 | 1264 | 1162 | 16.7 | 16.7 | 150 | 33 | 1 |
| esalen | 1149 | 1122 | 2344 | 2159 | 763 | 742 | 16.7 | 16.7 | 83 | 67 | 0 |
| mcway | 1222 | 1158 | 2401 | 2196 | 1062 | 919 | 16.7 | 16.7 | 416 | 33 | 4 |
| partington | 1260 | 1198 | 2434 | 2273 | 1359 | 1219 | 16.7 | 16.7 | 633 | 33 | 1 |
| nepenthe | 1180 | 1150 | 2416 | 2256 | 926 | 906 | 16.7 | 16.7 | 100 | 83 | 0 |
| big_sur | 1158 | 1130 | 2358 | 2190 | 1115 | 1093 | 16.7 | 16.7 | 117 | 83 | 1 |
| molera | 1134 | 1102 | 2341 | 2202 | 873 | 872 | 16.7 | 16.7 | 117 | 83 | 1 |
| point_sur | 1279 | 1206 | 2473 | 2304 | 1171 | 1030 | 16.7 | 16.7 | 367 | 50 | 1 |
| little_sur | 1234 | 1159 | 2448 | 2280 | 963 | 830 | 16.7 | 16.7 | 50 | 33 | 0 |
| bixby | 1179 | 1101 | 2435 | 2239 | 1149 | 1005 | 16.7 | 16.7 | 50 | 17 | 0 |

What changed. A stretch's survey, its roadside and the squares of its plants are made a few milliseconds a frame (`road.bits`, `"spend"` in `plants_web`); a survey is planted when the ground under it is drawn; far trees stand in squares of 384 m with one form a kind; and the page holds each survey only within 500 m of the road's edges (`SURVEY_KEEP` in `tools/story_web.py`, the engine's `tools/landscape/thin.py`: 20.6 MB to about 6 MB a stretch in memory, 57 MB less on the wire in all).

**Met:** the median is 16.7 ms on every stretch. Draws are at most 144 over the bare page (budget 200). The frame of 0.4 to 0.9 s at each join where the car waits for ground is gone (now 67 to 133 ms there; the bare page has 50 to 100 ms at the same joins).

**Not met:**

- Frames: five joins have one frame over 100 ms, and mcway (417 ms, four frames over 100), partington (633) and point_sur (367) have a long frame in the middle of the stretch, a different stretch from run to run (the run before: lucia 350, point_sur 483, little_sur 333). The page compiles 21 to 53 more shader programs on the way than the bare page (`missed` 57 to 89 against 36): the plants' and the roadside's programs are not in the recorded list, and a program compiled in Chrome costs such a frame. Not proven to be the whole cause.
- Graphics: 12 to 78 MB over the bare page; over 60 on big_creek (+65), mcway (+64), partington (+62), point_sur (+73), little_sur (+75) and bixby (+78).
- Tab and graphics together: 115 to 214 MB over the bare page, against a budget of 80. Measured apart on five joins: roadside alone +8 to +53 MB, plants alone +15 to +90, both together +127 to +204. The difference is one step of the page's heap: it grows by a fifth at a time, the bare page stays 30 MB under the step from 344 to 412 MB, and either of the two alone stays under it as well, both together do not (before the sparse survey there were two steps, to 495 MB). A heap never shrinks. So either plants and roadside together fit in about 25 MB of heap at their worst moment, or the web template grows its heap in smaller steps, or the bare page's own peak at a join comes down.

Draws by part, in the thirty views (with the part hidden and shown): trees at most 69, scrub 36, ferns 17, roadside 29.

`chase14.jpg`: the chase view, which is what a player sees, just after each of the 14 joins of that drive. Open faults seen in the chase view at the joins: at the southern start of kirk_creek the verge stands as two brown bands in the sky with tufts around them (not the sheet: no point of an edge lies far from the next, and all lie on the stretch's own ground; not ground that is still arriving: the roadside now waits for it; cause not found); at big_sur a slab of far ground stands in the sky to the north for a moment after the join.

### Fifth step: the faults at the joins, shaders recorded with plants on, on main with the memory batch (29 December 2026)

Atum World `c621e4db` (with main `011223d3`), the game with main after #117. The same drive: 15 stretches, Chrome on the Mac mini (a returning visitor's numbers: macOS keeps Chrome's Metal pipelines outside the profile), 110 mph, device pixel ratio 1, 14 joins, no errors in either run. `tools/story_programs.json.xz` was recorded on this page with plants and roadside on (`tools/story_record.sh`, 768 programs).

| Stretch | Graphics MB, with | without | Tab and graphics MB, with | without | over | Draws, with | without | Median ms | Worst frame ms, with | without |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| pacific_valley | 1126 | 1090 | 2111 | 2049 | +62 | 816 | 735 | 16.7 | 50 | 50 |
| kirk_creek | 1111 | 1097 | 2215 | 2173 | +42 | 732 | 788 | 16.7 | 67 | 83 |
| lucia | 1026 | 1018 | 2106 | 2074 | +32 | 542 | 544 | 16.7 | 67 | 283 |
| gamboa | 1058 | 1033 | 2153 | 2059 | +94 | 800 | 804 | 16.7 | 67 | 67 |
| big_creek | 1191 | 1145 | 2249 | 2166 | +83 | 1245 | 1174 | 16.7 | 83 | 33 |
| esalen | 1135 | 1118 | 2244 | 2181 | +63 | 743 | 742 | 16.7 | 100 | 67 |
| mcway | 1205 | 1157 | 2295 | 2184 | +111 | 1053 | 907 | 16.7 | 100 | 133 |
| partington | 1241 | 1190 | 2342 | 2226 | +116 | 1358 | 1238 | 16.7 | 67 | 33 |
| nepenthe | 1168 | 1146 | 2360 | 2229 | +131 | 912 | 906 | 16.7 | 100 | 67 |
| big_sur | 1156 | 1123 | 2297 | 2220 | +77 | 1154 | 1093 | 16.7 | 83 | 83 |
| molera | 1144 | 1094 | 2271 | 2182 | +89 | 910 | 875 | 16.7 | 83 | 83 |
| point_sur | 1266 | 1205 | 2415 | 2266 | +149 | 1144 | 1045 | 16.7 | 83 | 50 |
| little_sur | 1214 | 1156 | 2383 | 2217 | +166 | 937 | 830 | 16.7 | 34 | 33 |
| bixby | 1157 | 1096 | 2323 | 2171 | +152 | 1124 | 1005 | 16.7 | 67 | 33 |

- Median 16.7 ms everywhere. Draws at most 146 over the bare page. Graphics at most 61 MB over (point_sur and bixby 61, budget 60).
- Worst frame with plants and roadside: 34 to 100 ms; one frame over 100 ms in the whole drive (esalen, 100.1). The bare page has 33 to 283 ms on the same drive. The frames of 367 to 633 ms of the fourth step are gone with the recorded programs. Still compiled on the way with plants on: 36 programs by the end (`missed`), none on the bare page; the recording's own last round misses 15, so one pass of recording does not find them all.
- Tab and graphics together: 32 to 166 MB over the bare page; inside 80 on pacific_valley, kirk_creek, lucia, esalen and big_sur, over on the other nine. The heap now grows in small steps (to 385 MB with, 317 MB without), and what is in use at the joins is the same with and without (290 against 295 MB at Bixby): the 68 MB are a height the heap reaches once while plants and a roadside arrive, and a heap never shrinks.

The faults in the sky:

- kirk_creek's two brown bands were the verge of the stretch behind (pacific_valley), measured in the page: none of its points stood more than 2 m over its own ground, but its sheet reaches over the neighbour's ground, where its own ground is not drawn and is not the neighbour's. Each stretch now lays its roadside only on its own ground (`Roadside.only`). Gone in `chase14.jpg`.
- big_sur's slab of far ground hangs there at the join and is gone four seconds later (`chase14_later.jpg`). The hills now give way only where a stretch's ground is drawn, which was a real gap but not this one: the slab is still there. Not found.
- Bare ground without plants, verge or detail right after a join (kirk_creek, lucia, gamboa, esalen, big_sur, molera): only at the seven joins where the car arrives before the stretch does at 110 mph; four seconds on plants stand everywhere, and the verge on all but kirk_creek, gamboa and esalen. Not driven at 55 mph yet.

`chase14.jpg` is the chase view just after each join of this drive, `chase14_later.jpg` four seconds on. `sheet15.jpg` is of the fourth step.

### Two more stretches beside their photographs

Looked at and measured, not kept: Point Sur from Highway 1, 19 September 2013 (Tuxyso, CC BY-SA 3.0) and 25 June 2005 (Hest6960, public domain); Highway 1's bridge over the Big Sur River, 11 March 2025 (Joe Mabel, CC BY-SA 4.0), all on Wikimedia Commons. Medians of patches, sRGB:

| Patch | Photograph | Ours (`point_sur b`, `big_sur b`) |
| --- | --- | --- |
| Point Sur: the plain beside the road | 88 83 73 (September), 105 92 44 (June) | 193 180 140 |
| Point Sur: dry grass at the road's edge | 181 153 88 | tufts on a verge of 153 130 100 |
| Valley: conifers | 47 55 34 | 17 22 10 |
| Valley: leaves in the light | 136 144 120 | 53 54 15 |
| Scrub near the road (any stretch) | 66 69 57 (Bixby's hill) | 48 51 11 |

Two tones are wrong. The plain at Point Sur is twice too bright: it is low brown scrub and iceplant, and ours is the aerial photograph's straw under the `dry` tone that fits Bixby's field. It needs a tone of its own stretch, which the road cannot yet be told. And every plant near the eye has a third of the blue it should have (blue over green 0.2 to 0.3, in photographs 0.6 to 0.8), so trees and bushes are yellow where the photographs are grey-green; the trees are also darker than the valley's. Not changed yet: both want a look in Chrome after the change.

Also seen on the sheet: the verge of 5 m of tan gravel fits Bixby and the open coast, and is too broad and too bare under the redwoods; `mcway a` has a grey block in a far crown.

## Sixth step, unfinished at the checkpoint of 29 December 2026 (`wip:`)

Game `feat/highway-alive` is still pinned to Atum World `80c7d89a` (both mains merged, #118). The engine's work of this step is pushed as `f1480f87` on the engine's `feat/highway-alive` (`wip:`), **not pinned here and not seen in a page**. What is in this commit works with the pinned engine: three debug words in `game/story.gd` (`ray:U:V`, `off:PATH` / `on:PATH`, `near:METRES`), options of `tools/road_memory.mjs` (`--probe U,V`, `--probe-off a,b`, `--arrive SECONDS`, `--whole`), and a key `"tints"` in the 15 sheets `game/data/stretches/*/roadside.json` which the pinned engine does not read.

1. **The slab at big_sur: found, no fix of its own.** The game stopped at the join, the ray through the slab (0.42, 0.32 of the picture) meets only big_sur's own pieces of ground, nepenthe's (1.1 to 5 km off, high) and one planting of far trees. Hidden one by one: with `nepenthe/` hidden the slab is gone. It is the ground of the stretch behind, in its right place, over sky where big_sur's own far ground is not drawn yet (it comes 0.5 to 4.5 s later). `--bare` has it, and so has the published page. The page carries no far hills, so my guess of the fifth step was wrong. Its cure is the second point.
2. **Bare ground after a join: before is measured, after is not.** Seconds from the join until the first edge and the first trees stand within 300 m (`checkpoint/before110.txt`, `before55.txt`; M, Chrome on the mini):

| Join | edge 110 mph | trees 110 | edge 55 mph | trees 55 |
| --- | --- | --- | --- | --- |
| kirk_creek | 12.9 | 3.6 | 12.1 | 3.9 |
| lucia | 7.3 | 2.9 | 7.1 | 3.1 |
| gamboa | 8.5 | 3.7 | 7.9 | 3.4 |
| esalen | 11.5 | 3.7 | 10.0 | 3.6 |
| nepenthe | 11.2 | 3.4 | 11.0 | 3.4 |
| big_sur | 17.9 | 5.2 | none in 20 s | 6.3 |
| molera | 14.1 | 4.9 | 15.6 | 6.1 |

   At the other seven joins both stand at 0.0 s. So the verge is late, never missing. A fault of the measurement: at these seven joins the test sets the car down already beyond the line (the road's last 700 to 1,200 m lie in the next stretch's rectangle), so it "crosses" the moment the stretch joins; a drive through (`--whole`) has not been made and is the honest number for 55 mph. The engine's answer (asked by time, sheet and survey asked on `coming`, edge in rings nearest first, plants by their own reach) is written and tested there only.
3. **Heap: written, not measured.** `Roadside.rings = [300, 600]` in the engine. If it brings less than 30 MB, set it back to `[300.0]`.
4. **Verge colour: tints are in the sheets, the engine that reads them is not pinned.** Made by `checkpoint/verge_try.sh ID` (the engine's `tools/streets/verge_tone.py`) from the aerial photographs in the main checkout's `build/ID/aerial.png`; then the sheet's `"tints"` copied into `game/data/stretches/ID/roadside.json`. 32 to 90 tints a stretch; medians from sRGB 119 114 92 (bixby) to 173 160 134 (pacific_valley). Not seen in a picture.
5. **Yellow line: in the engine (`line_yellow` linear 0.541 0.358 0.045, inside the federal box), not seen.**

To go on, each line through `~/Wanderlust-native/tools/heavy.sh` where it opens a window or builds (`REPO` = this checkout, `E` = the engine's):

```sh
cd $E && sh tests/run.sh country && sh tests/run.sh streets && $GODOT --headless --path . --script res://tests/anka_browser.gd
cd $REPO/places/bixby && python3 engine.py candidate $E f1480f87f6741544a647c45c3f0b31e03cb9f1b8 feat/highway-alive
$GODOT --headless --path game --script res://tests/roadside.gd; $GODOT --headless --path game --script res://tests/story.gd
REPO=$REPO sh sources/road/views/checkpoint/page.sh        # needs 5 GB free; writes ~/Wanderlust-native/work/hw/story
REPO=$REPO sh sources/road/views/checkpoint/s2.sh after    # ARRIVE lines at 110 and 55 mph, to set beside before*.txt
REPO=$REPO sh sources/road/views/checkpoint/mem.sh on110 --mode full-road --speed 110 --shots DIR      # and bare110 with --bare: heap, frames, chase14
```

The scripts are copies of what stood in `~/Wanderlust-native/work/hw` with the paths made relative; they were not run from here. Only on the mini's disk, not in Git: `~/Wanderlust-native/work/hw/slab` (57 MB of pictures of the hiding, `four.png`, `six.png`, `pub2.png`), `hw/mem/*/out.txt` in full, `hw/verge/*.plan.json`.

Kept for the batch after: burnt decks (kirk_creek b, mcway), the grey block at mcway a, the edge line at big_creek a, asphalt patches and tyre tracks, the lucia view, Point Sur's plain, blue in leaves, the valley's conifers, orange road cuts, the lookout's path.

### Rebuilding the edge and verifying a download · 29 December 2026

Road paint in the story and standalone drive now comes from the same shared yellow sample. Rebuilding the verge uses the real corner of the source colour grid, including the cropped Bixby sheet. Without the licensed input image the recipe keeps the earlier samples at their existing coordinates. Once the layered terrain is in graphics memory only the five distinct texture names are eligible for release. Numeric exposure and colour controls never go to the file cache.

Run `PYTHONPATH=atum python3 tests/verge.py` from the Bixby folder for an offline rebuild and a second, freshly sampled rebuild. The test uses the installed ground image as a fixture. It checks geometry, the bounds of the colour grid and the manifest's exclusion of the separate roadside sheets. A bare filename there used to make the twelve unmodified packs fail verification. All 24 entries now pass `python3 atum/tools/play/store.py check store.json`.

The browser probe counts ground positions inside both the new section and the requested radius. It checks individual trees for a patch touching either boundary. A whole batch counts at once only when entirely inside both. Keep the check off during timing runs. The engine's default ring is 300 m. No reduction above 30 MB on the target machine has been demonstrated.
