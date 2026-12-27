# Malibu One native controller

Local implementation checkpoint, 19 December 2026. The playable slice runs from station 15100 through 18000 on Pacific Coast Highway. The browser game and its saves are unchanged. The native checks below establish a specific gameplay path. Visual parity, live input feel, audio and performance still require an assembled scene.

## Integration

Run `node godot/route.mjs "$stage/data/route.json"` from the repository root with the existing npm dependencies installed. The parent directory must exist. Passing the data directory also works. The isolated tests copy the scripts to `res://malibu/`. The [assembled build](../godot/README.md) puts them in the project root instead. Keep the JSON in the exported project as a non-resource file. No JavaScript or networking runs in the game.

```gdscript
var game = preload("res://malibu/game.gd").new()
add_child(game)
game.capture = taking_stills
game.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
if taking_stills:
    game.preset(5)
```

Call setup once. Use an identity parent. Native coordinates in metres equal Three world XYZ minus [-15000, 0, -3000]. Y is up. Yaw zero faces −Z. Yaw is in radians. Station increases northbound. The local road frame points +X inland and +Z southbound. The pier's own +Z points out to sea.

* Attach the Model Y under `game.car` and other car art under the twelve stable nodes in `game.traffic`. The controller owns their transforms and the current `game.camera`. The parent supplies lighting, water, environment and art. Read `speed` in m/s, normalized `steer`, `wheel_angle` in radians, `driver_view`, `charging`, `hour` and `rain` (0–1).
* Place the separate avatar at `feet`, facing `facing`. Add π for a +Z-facing rig. Use `driving`, `walking`, `running`, `gait` (0–1), `seated` and `first_person` for visibility and animation. A seat supplies the floor position at the seat centre. Use `sips`, `cupholder` and `sip_time` (remaining seconds) for the cup.
* Set `capture` before setup or pass a user argument beginning with `--capture`. Capture suppresses loading, saving, input, simulation ticks and HUD. A 1-based `preset(index)` updates the camera immediately. Call `refresh()` after externally changing the pose. Leave the restored pose alone on a normal launch.
* Godot physics ticks drive the game. Headless replays can call `press(keycode, shift)`, `look(dx, dy)` in radians and `step(seconds, forward, right, fast, brake)` at 60 Hz with the physics loop stopped. All arguments following the first in press and step have defaults.

## Playing the route

Start 1 puts the driver in the Moonbucks bay. F exits on the driver's side. Walk around either bumper to the opposite side. E at a red charger connects the car. Return and unplug before boarding. Enter through the central opening. Press E at the counter to order, again to pay $3.50 and once more to pick up the cold brew. Return to the driver's door, press F and then G. At the pier, exit, walk through the arch along the centre aisle and approach a bench on either side. E sits or stands. 4 takes a sip over 2.9 seconds. A cup returns to the holder on boarding.

| Input | Native behavior |
| --- | --- |
| WASD, Space | Accelerate, reverse, steer and handbrake. Manual input cancels assist. On foot, walk relative to the camera and jump. Shift runs. |
| Drag or arrows, C | Look around. Cycle chase, wide, hood and driver views. On foot toggle third and first person. |
| G, T, minus and equals | Toggle assist, cycle the four destinations, adjust cruise by 5 mph. Arrival normally selects the other end of the coffee drive. |
| B then 1, 2 or 4 | Use a snack, 125 ml of water or a sip of coffee. E at the shelf, cooler or restroom uses that service, and E at a mast of the [traffic lights](godot-signals.md) presses its button. |
| R | Return to a clear driver's door or reset the car to its local lane. An empty battery gets the browser's roadside boost. |
| Tab, Esc, F5, F9 | Hide HUD, pause, save or load the manual slot. |
| T, then 1 to 4 | A list of the places with how far each is. The number sends the car there by itself; T again goes on to the next. A new trip begins with this list, and any key for driving puts it away. |
| Shift and 1 through 6 | Go on at the shop as driver, at its entrance, on the coast, at the pier gate, on a pier bench or in the studio. Only the place changes: money, needs, purchases, distance and time stay. |

The automatic slot is `user://malibu-one-v1.auto`. It updates every 12 simulation seconds (5 in a browser), a second after money changes, on window close or application pause, and when a page goes out of sight. The one before stays as `.old`. F5 and F9 use `user://malibu-one-v1.manual`. Writes use a temporary file followed by rename. Native Variant data without objects preserves exact transforms, motion, needs, transaction progress, traffic, seat and stand position, cup, wallet, clock and destination. The schema targets this version and route. Pause, transient notices and the save timer are presentation or scheduling state. The native slots have no browser migration.

## Source and parity evidence

The content compiler imports the rounded drive path, Malibu chapter, service layout and station points, boarding landing, driver eye, vehicle, goods, traffic lanes, terrace and pier footprint recipes. It samples both speed envelopes and regional rail gaps. It filters nearby oriented building bounds from the existing public geography sectors. The pier tie-points, bench spacing, Moonbucks identity and a subset of station and pier contact rules remain hand-transcribed from renderer modules. Recheck them when changing those modules. The JSON contains 2,901 road samples and 112 building footprints in 292,479 bytes. Retain the geography attribution in [DATA.md](../DATA.md). No new art, data download, add-on or runtime dependency.

The existing Bush Street Godot driver demonstrates local input, yaw and camera frames. Its short straight road has no station navigation or trip economy. This port uses native transforms, offline JSON and the existing simulation equations. That keeps contact independent of imported visual meshes and avoids an additional vehicle physics runtime. The browser's optional Rapier body motion remains outside the port.

| Area | Headless evidence on Godot 4.7.2 | Remaining differences |
| --- | --- | --- |
| Manual Model Y | 954 frames compared with production accelerate, rack, slide and corner functions. Maximum absolute error across speed, wheel angle, yaw and heading was 0.000000973 or less. Dry and wet launches, slides, braking and reverse. | Flat asphalt arcade path only. No touring preset, suspension, grade, sand or collision impulses. |
| Assist | Dunes to Moonbucks at 15443.478, pier at 17697.477, wet return to Moonbucks at 15444.520. The round trip including approach covered 4,634.41 m. A separate pier departure reached Surfrider at 17964.465. Takeover, braking, reverse and moving exit lock passed. Choosing a stop behind the car at cruise speed brakes in lane, then makes the U-turn. Both directions are covered by the gameplay check. | Fixed traffic lanes with headway and yield rules. No overtaking, signals, automatic service planning, pedestrian assist or comprehensive recovery. Surfrider and Dunes are road pins. |
| Contact | Walked the browser regression's bumper route, counter, pier gate and opposite benches. Checked charger, glass, bench, rail, deck end and car exclusion. | Bounded road verge, forecourt and deck. The assembled build adds three sampled beach strips. Swimming, fishing, full terrain, streamed prop contact and far-side automatic boarding are still absent. Sector filtering omits ground-height rejection. |
| Services and needs | Restored charge in progress and paid order, checked full battery, unplug lock, no duplicate payment, three sips, caffeine, carry and cupholder. Snack and water use passed. | Simplified instant transactions and boarding. The integrated scene adds visible staff, a charging lead and swinging doors. The complete handoff, market, lodging and coordinated body motion are still absent. |
| Persistence and display | Fresh instances compared every saved field. Separate Godot processes matched a timed moving autosave and a manual bench save exactly. Five presets, camera switching and capture isolation passed. | No assembled visual, controller latency, audio or hardware frame-rate check. Parent must verify HUD legibility, camera clipping, player poses and prop contact with rendered art. |

## Focused verification

Use a disposable directory and a unique project name for the test profile. Set GODOT to the 4.7.2 executable. These checks need no GLBs or display. Inspect the output for script errors as well as exit status.

```sh
stage=$(mktemp -d)
mkdir -p "$stage/data" "$stage/malibu" "$stage/tests"
printf '[application]\nconfig/name="Malibu test %s"\n' "$$" > "$stage/project.godot"
cp godot/malibu/*.gd "$stage/malibu/"
cp godot/tests/*.gd "$stage/tests/"
node godot/route.mjs "$stage/data/route.json"
node godot/tests/handling.mjs "$stage/data/handling.json"
"$GODOT" --headless --path "$stage" --script res://tests/handling.gd
"$GODOT" --headless --path "$stage" --script res://tests/gameplay.gd
"$GODOT" --headless --path "$stage" --script res://tests/resume.gd -- write
"$GODOT" --headless --path "$stage" --script res://tests/resume.gd -- read
```

The coordinator owns assembled-scene review, browser regression, builds, source notices and release decisions. This isolated gameplay checkpoint runs only the focused native tests.
