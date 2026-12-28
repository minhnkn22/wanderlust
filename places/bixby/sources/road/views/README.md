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
