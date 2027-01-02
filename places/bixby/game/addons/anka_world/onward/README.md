# onward

A road longer than one place, driven without a stop and without a curtain. `tools/landscape/onward.py` cuts it into stretches of about 4 km, and this plays them one after another.

- `road.gd`: which stretches are there. It reads the next one on another thread when somebody comes within 3 km, lets one go that lies 4.2 km behind, and moves the whole world back when somebody drives over an end.
- `stretch.gd`: one of them, out of its folder: ground, streets, bridges, sea, plants, those who stand there. A place of one stretch can use it alone.
- `grown.gd`: what grows on all that are there, told as one ground, so that one pair of thickets does for the whole road.
- `corridor.gd`: links roads and towns across `connections.json` (plus optional `registration.json` `ends` and `marks`) without a black frame — pre-staging the next road or town ahead of the crossing while the current one stays drawn, cancelling and freeing unused staged scenes on turn-back, handing over the car with its capped speed, pose and autopilot (`handoff_pose`, `apply_ride_handoff`), cooling down safely when a target is unavailable, counting a car that has gone past the exit's circle, up to `past_end` metres or the exit's own `"beyond"`, as one that crosses, and retiring the old scene only after the new one is live (`tests/anka_corridor.gd`).
- `../origin.gdshaderinc`: patterns that stay where they are while the numbers change under them.

```gdscript
road.look = {"scans": scans, "ground": {...}, "sea": {...}, "plants": {...}, "hills": [...], "finishes": {...}, "bridges": {...}, "bind": rig.bind}
add_child(road)
road.open("res://data/road.json", "res://data/stretches")
road.start("bixby", at, 1200.0)                          # behind a curtain. What lies further off than that comes while one plays
road.moved.connect(func(by):                             # everything of your own that has a place
	walker.ground = road.here.town.footing
	walker.carry_over(by)
	ride.carry_over(road.here.town, by, {"net": road.here.net, "to": road.onward()}))
func _process(dt):
	...                                                  # somebody walks or drives
	road.cross(body)                                     # before the camera gets its place
	road.follow(dt, camera.position)
```

A stretch whose folder has `houses/` from [tools/houses/scattered.py](../../../tools/houses/README.md) shows them in place of the town's plain boxes, each house on one side of the line only. The things to bump into stay the town's.
With a `swell.json` of [tools/landscape/swell.py](../../../tools/landscape/README.md) the sea of a stretch bends over its bed. One that was reckoned for another way or length than `look.sea` has is left alone, and the waves run straight.

A `falls.json` of [tools/landscape/falls.py](../../../tools/landscape/README.md) is drawn as well, each fall by the stretch in which it lands, and `road.falls()` has all of them for `audio/fall_sound.gd`.
Tell them the light with every change of the hour, `road.light(sky + sun * 0.3, to_sun, share_of_lamps)`: stretches that come later hear it too.

## Files that come later

`later.gd` brings files after the game has begun, the nearest first, from a folder beside the page. What lies in the game is handed over at once, so an app and a page share the lines that ask. Reading takes all that has come in a frame: Godot's own 64 kB a frame are 2 MB a second at 30 frames, whatever the line can do. `later.cancel(path)` drops an unneeded request, and `Later.clear_dir(path)` truncates and removes a disposable staging folder so Emscripten MEMFS reclaims its buffers immediately.

A road that comes in pieces ends where the line does. `later.keep_ahead(paths)` has the page fetch what lies further on while nobody waits for anything, one file at a time and after a calm second (`later.calm`), into the browser's own store and not into the game's memory. `road.files_ahead(id, step, count)` names the files of the next stretches (`Road.needed(manifest[id])` those of a detailed road that is not open yet), and `later.kept(paths)` counts those the browser has. Tell it again as one drives:

```gdscript
later.keep_ahead(road.files_ahead(road.here.id, step, 24))     # every few seconds, or at each new stretch
```

Asking for a kept file later brings it from the store, also without a line. That needs the page's `courier.js` of the same version and a server that marks the files as immutable, as `serve.mjs` does of what `publish.mjs` has laid out. Twenty-four surveyed stretches of 3.5 km are about 15 MB. A detailed one can be 50 MB, so two of them do. `later.silent()` says for how many seconds nothing has come although something failed: show that to somebody who stands at the end of the road.

## Threadless browsers (`incremental` and `manifest.json`)

A failed read consumes the download. `failed_stretch(id)` then stays true and background loading skips it until the game calls `bring(id)` again. A fresh request clears the failure. The current stretch stays playable.

When `road.incremental` is true (default in web exports without threads), `road.gd` reads approaching stretches one step per frame via `Stretch.Reader`, `land.gd` builds `batch_size` (2 on web) terrain pieces per frame without `WorkerThreadPool`, and `town.gd` parses one section per frame. When stretches live beside the page rather than inside `index.pck`, a `manifest.json` in the stretches folder lists each stretch's core files (`town/{town.json,land.bin,levels.bin,network.json}`, `ground.webp`, optional `shore.json`/`swell.*`/`growth.*`/`floor.webp`/`houses/*`/`bridges/*`). With `road.later` set, `road.open()` recognizes manifest stretches, `road.bring(id)` / `_next()` fetches and validates core files into a disposable temp directory outside `user://` (never mounting a PCK), `town.gd` streams only nearby `.glb.bin` sections on demand via `later.ask()`, and `road._leave(id)` cancels pending fetches and deletes the staged directory on eviction. Native threaded behavior is unchanged.

A stretch read that way has its ground first. If the look has `plants`, `growth.json`, `growth.bin` and the floor's picture are fetched after it is shown and the plants stand then; `road.brings(id, "roadside.json")` tells others (`streets/roadside.gd`) that a file of the stretch travels, to be asked of `road.later` under `road.folder/id/`.

## Why the world moves

Numbers of 32 bits place a thing to a millimetre within some 8 km, and to 3 cm after 400. So every stretch counts metres from its own middle. Whoever goes 16 m over an end is in the next, and in that frame everything
moves by `moved(by)`: cars, walkers, rain, sounds, plants. `by` is a whole number of metres and of 192, so tiles, sections and dice for plants fall where they fell before. Whatever keeps a place of its own has a
`carry_over(by)`: `streets/ride.gd`, `traffic.gd`, `driver.gd`, `fleet.gd`, `walking/walker.gd`, `weather/rain.gd`, `audio/voices.gd`, `passes.gd`, `calls.gd`, `coast_sound.gd`, `planting/thicket.gd`. A new system needs one too.

A saved game names the stretch beside the place. Read it before anything is built and start there at once: a place that is built where the game begins and then where it was saved takes twice as long.
`start()` in a running game, to load one or to look at another place, may let go of the town that a ride still stands in. Carry the ride over afterwards, as in
`moved`, with `by` from the old `origin` to the new one. If `start()` returns false, nothing has changed: tell `keep.refuse(slot, why)`, or the next save overwrites a game that only lacks its stretch.

## Surveyed road

`profile_road.gd` extends this same road for a sequence of [surveyed profiles](../../../tools/landscape/README.md#connecting-adjacent-lanes). Use one driver, one walker and one place-specific appearance while the origin moves. Store a saved position as a section ID plus a local pose and the catalogue stamp, or register it by station and direction.

```gdscript
const ProfileRoad := preload("res://addons/anka_world/onward/profile_road.gd")

func open_survey(parent: Node, folder: String, appearance: Dictionary, queue, station_m: float):
    var road := ProfileRoad.new()
    road.look = appearance
    road.options = {"side":"right", "speed":18.0, "budget_usec":4000}
    road.later = queue
    parent.add_child(road)
    if not road.open(folder.path_join("index.json"), folder):
        road.queue_free()
        return null
    var id := road.locate(station_m)
    road.bring(id)
    while not road.ready_stretch(id) and not road.failed_stretch(id):
        await parent.get_tree().process_frame
    if road.failed_stretch(id) or not road.start(id,road.pose_at(station_m).origin):
        road.queue_free()
        return null
    return road
```

Use `null` for a local queue. For a browser, the existing `Later` fetches two files per section. Keep the index and its one links file local. The index path and the directory of remote sections may differ. `bring` makes one bounded request, which a later choice or `cancel_bring` can supersede. Both byte counts and hashes must agree. The current section survives a rejected or timed-out load. Use `trim_to_current` when leaving. A synchronous local `start` can finish behind a curtain.

- `road.row(id)` gives the catalogue entry. `locate(m)` uses the section beginning at the given station when two share it. `station(p)` returns the distance in metres for a point in the current frame. At a grade separation pass the body's actual height. When a bridge and the road beneath it belong to different loaded sections, `whose(p)` and the footing select the nearer deck vertically.
- `pose_at(m, step, lateral_m)` gives a transform in the current frame. A positive step follows increasing station. A negative step faces the other way. Omit the offset to use the place's driving side. An explicit lateral offset always uses the survey's positive right axis. The section must already be loaded. `onward(step)` reaches into the measured overlap so the driver keeps moving through a change of frame.
- Call `occupy` with the player's and car's positions before `cross(body)`, and `follow(dt,eye)` afterwards. Carry the player, traffic, driver and other local positions in the `moved` handler as on the ordinary road. Install `here.town.footing` for the walker and `here.net` for traffic. At most two published stretches remain. An occupied neighbour cannot be evicted. Hold movement where `whose(point)` is absent until the next section is ready.
- `here.scene` supplies the [land, plants and deck](../landscape/README.md#building-the-surroundings). Pass through its `paint`, `green`, `plants` and `water` settings in `options`. The existing `came` and `left` signals let the caller install and remove plants or other local detail. Set `options.credit` to the map notice. `look.sea` uses the current terrain's depth mask with the shared moving sea. The first coastal section prepares the sea in its ordinary build queue. Pass `look.bind` to carry the same haze across the horizon. Changes of frame keep the swell phase and update the bed in the new coordinates.
- For a place using the shared roadside renderer, set `options.roadside` to that script and `options.verge` to its appearance. Measured rails use one visual and collision definition. A plain beam and posts work when no renderer is supplied. Estimated fallback dimensions are 0.79 m high, 0.31 m deep and 1.905 m between posts. Set `options.rail_spacing` in metres to change the spacing with either renderer. A measurement inside the outer lane is moved just beyond the driving surface. The road builder adds no rails from scenery alone.
- An interior rail cut shares one post. Both wall builders continue through it. In a roadside sheet, `entry_dir` or `exit_dir` is an optional unit tangent `[x,z]` at a cut, directed along the points. Real ends still taper to the ground.
- On an odd lane count, the guiding lane leaves room for the first dash on the busier side. During a taper, a stripe fades in as space per lane reaches 2.4 to 2.6 metres. No extra width is added to the surveyed road.
- The network supplies a through lane in each direction, with the same straight connectors and terminal traffic exits as town roads. Additional observed lanes are drawn and can be driven manually. Junction turns, a divided median and lane changes need local street design. Set the speed in metres per second. Pedestrian contacts use the drawn triangles and the shared footing, including both sides of a loaded join.
- The network takes ownership of its lane array when loading begins. If a restart evicts the old section before `Traffic.carry_over`, the old lanes stay readable through the last vehicle's handoff.
- `shore()` gives the [coast sound reader](../audio/README.md#a-coast-and-birds) the length and estimated exposure of each run of observed shore, once per span even at a change of origin. Runs group about 24 m of line, following the size in `tools/landscape/shore.py`. A missing crossing, a change of side or a jump beyond three station spacings and 24 m breaks the line. Exposure uses the projection of the swell onto the landward direction of the cross section. A profile alone cannot measure shelter by a distant headland. `height_at` samples the indexed bare terrain directly, including the seabed. The sound reader budgets the first round and subsequent rounds alike.
- A spatial index uses 48 m blocks. Preparation is incremental, with a default target of 4,000 microseconds per frame. A batch completes before returning. Allow separately for decompression, mesh upload, scans and first shader use. One pending load and two published scenes are the upper bounds. `tests/anka_profile_drive.gd` exercises the same ground, traffic and autonomous driver in a winding climb and an estuary crossing, in opposite directions and on different driving sides.

### Plants on a profile road

Set the following before calling `open` on a profile road. Use the species names in the regional `planting.json` and supply the folder through the existing `look.plants.folder`.

```gdscript
road.options.plants = {"T":9.0, "G":5.0}
road.options.growth = {
    "kinds":["spire", "broom", "rush"],
    "cover":{"T":{"kind":"spire", "height":[6.,10.], "breadth":[4.,6.], "clearance":4., "scatter":2.5},
             "G":{"pick":["broom","rush"], "height":[.6,1.], "breadth":[.8,1.5], "rate":.7}},
    "fixed":{"hill":[["spire",32.,-12.,0.7,9.2,5.0]]},
    "view":{"variants":1, "near":22., "mid":90., "far":750., "tile":144., "spend":.9}
}
```

`plants` maps cover letters to spacing in metres. `growth.cover` supplies the corresponding species and dimensions. `rate` in [0,1] thins roots deterministically. `scatter` moves estimated roots by up to the specified metres, capped at 40% of the spacing and rounded to the nearest 1/32 m on each axis. It keeps each plant on the same cover and samples its new ground height. `green:true` screens out grey samples of developed ground. `clearance` checks the road under a crown at four offsets in metres. `fixed` adds observations by section id, each row giving kind, local x and z, turn in radians, height and breadth in metres. A known crown takes precedence over estimates under it. Trees avoid buildings, travel lanes and surveyed paving. They are scenery without trunk colliders.

`plants_in(Rect2)` returns the current world rows for [Thicket](../planting/thicket.gd), including the ground height and species index. It works without plant meshes. With a folder the road grows one shared Thicket according to `growth.view`. The ordinary road calls to `follow` and `light` update its tiles and illumination. A new neighbour shares the active world frame and duplicate seam positions are drawn once. Eviction and rebasing invalidate only affected tiles within sight. Each retained root uses eight floats plus sparse grid entries. Budget separately for the shared species meshes and foliage atlas, which are loaded once per open road.

The road calls `look.bind` once per shared surface material across section changes and return visits. Keep the same callback and regional materials for the life of the road. Local materials remain with their own section.

## What was measured

Checked by `tests/road.py` and `tests/anka_onward.gd` on two invented roads, one south along a coast, one east over dry ground at 1,200 m on the other side of the earth, driven on the left. On California's Highway 1, from
Bixby Creek to Little Sur, both sides of the line know the lane within 0.08 m at the line itself and its height within 0.025 m. In the car's own hands no frame moved it more than 0.27 m, or 0.012 m up. On an M2 with 8 GB
that drive takes 11.7 ms a frame at 1280 by 720, 23 ms or less in 99 of 100 frames. The frame that goes over the line took 24 ms, and the worst one 67 ms.

## Limits

- Traffic runs in the stretch where somebody is. At the line those who are near go along, and further ones are new.
- Self-driving looks for its way within one stretch. `onward()` gives the next point on the way, 500 m into the next one.
- Two flat maps of a round earth fit exactly where the road crosses, and within a metre 1.5 km beside it. There a step in the ground may show from the air.
- A road that comes back to itself, or parts, is no list of stretches yet.
- A stretch that cannot be read ends the road before it, with an error in the log. It is not asked for again until the game starts anew.
- When a traffic light changes depends on the number of its junction within its stretch. One that is seen from both sides of a line may change its phase there.
- Pictures of the ground (`ground.webp`, `floor.webp`, and hills' `far.webp`) can be pre-packed as GPU-compressed ATEX (`pictures_pack.gd --pad4`, S3TC or `--bptc --out-ext .atex` with `.webp` fallback); `Ground.picture()` loads them without CPU WebP decode or RGBA8 expansion, cutting VRAM 4× and Chrome WebGL transfer memory. Staged core files are truncated and unlinked as soon as `Stretch.Reader` / `Stretch.read()` consumes them, and `growth.bin` is skipped when `look` has no `"plants"`.

## Giving up a stretch

The road starts asking for the ground, planting survey and roadside as soon as a stretch begins to arrive. Its position and the projected position use the same ranking when choosing a neighbour and when making room for it. A jump clears velocity. A failed read, a change of destination, leaving and freeing the road all release outstanding work. A companion requesting an extra file can listen for `cancel_extras(id)` and discard both the request and any unconsumed answer. Keep removal of a mounted object on `left` as before.

### Restarting across non-neighbouring stretches

A jump can evict the current stretch before traffic carries over its last poses. The old network is shared with traffic. Release the stretch’s reference and let the last owner free the arrays. Clearing its lanes in place during eviction loses the poses needed to place the vehicles on the new road. The standalone onward fixture checks a restart with a moving car and verifies the old network is then freed.
