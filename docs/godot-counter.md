# Moonbucks cold brew in native Malibu One

19 December 2026 · Local implementation on `0eacabf`. The coordinator owns scene capture, review and release.

## Play and persistence

Walk in from preset 2 and press E three times at the register. Ordering opens the cart. Payment charges the existing 350 cents once and starts a 1.2 s serve. The worker lifts the drink 122 mm and sets it down after 0.84 s. Leave it there and come back later, or press E during service. That third press claims the existing three sips immediately. The player takes a short checked step into reach and the 0.8 s pickup begins once the cup is down. The arms can overlap in time as the worker withdraws. One visible cup switches between actor tracks at the same position, orientation and scale.

Until the hand is back, movement, jumping, boarding, reset and sipping wait for the animation. The HUD can show three sips during that interval. An early sip input is ignored. Shift+4 remains the explicit pier shortcut with a paid drink. Looking toward the register on foot eases the third-person camera to the side so the receiving shoulder clears the cup. The first-person camera is unchanged.

[Game state](../godot/malibu/game.gd) owns both timers, the receipt and inventory. Only E changes ownership. Manual and automatic v1 snapshots include the seconds left in `serve_time` and `pickup_time`. Missing timers default to zero, so old paid orders wait on the slab and old held drinks retain their volume and sip progress. Pause freezes both timers. [People](../godot/malibu/people.gd) samples that state even after the shop has been out of sight. The worker and the seated customer use the same f12 model. Only the worker has the service role.

## Reuse and fit

The [existing exporter](../godot/people.mjs) uses the same [MIT Rocketbox assets](../ASSETS.md#microsoft-rocketbox-avatars), [captured idles and joint rotations](../src/cast.js), [hand and finger solver](../src/hold.js), [cup](../src/refreshments.js), glTF tracks and native AnimationPlayer. The [browser handoff](../src/handoff.js) supplies the grip, lift, release and retreat sequence. Its district tray uses a different prop and room axes. The roadside shop uses the carried cup throughout. Its scale is held constant across the exchange, then eased into the existing avatar-scaled carry pose. No new asset source, dependency or network request.

The [station geometry](../src/services.js) has a 1.18 m worktop spanning X 18.44–19.48 in the shop frame. The worker stands 13 cm closer than the previous idle placement. Stance, bend, shoulder motion, cup path, timing and camera are hand fitted. The exported `people-counter.json` provides the shared receiver pose, clock, rest point and camera. Regenerate all `people-*` files together with both runtime scripts. Repeating the export matched all 47 files byte for byte, totaling 13,545,075 bytes, up 329,306 from the previous fixture.

## Integration and evidence

Use Node 24, Godot 4.7.2 and a disposable generated project with the updated runtime scripts at its root. The focused test creates its own save name and disables production autosave. The standard check runner now includes this test. The final command runs it alone.

```sh
node godot/people.mjs "$project/data"
node godot/check.mjs "$project"
"$GODOT" --headless --path "$project" --script "$PWD/godot/tests/counter.gd" --quit-after 10
```

Require `Counter passed` and no script errors. The [test](../godot/tests/counter.gd) enters through the doors, tests insufficient cash, repeated E, early and delayed pickup, leaving and returning, pause, and reloads into fresh game and people nodes. It checks one visible exchange cup, a continuous path through transfer, worktop height, the camera ray to the lid against the player's skinned triangles, and the right palm reconstructed from the imported bones against the grip cylinder. The standard suite passed handling, the paid trip to the pier and back, cross-process saves and both drivers. A separate temporary check loaded actual v1 snapshots written by the previous native game script. All existing fields matched for cart, paid, collected, mid-sip and two remaining sips.

| Actor | Peak native palm error | Peak estimated fingertip pad error at export |
| --- | ---: | ---: |
| Worker f12 | 0.370 mm | 2.250 mm |
| Player pf | 0.501 mm | 2.049 mm |
| Player pm | 0.217 mm | 1.312 mm |

The exporter sampled at 60 Hz and found no body vertices below the slab top beyond its near edge. The largest measured elbow or wrist step was 83.2 mm. The headless lid checks sample every sixth step on the default approach. These tests omit continuous triangle clearance, arbitrary camera angles, shading, GPU cost and perceived motion quality.

For assembled scene comparisons use `--capture-trial` to isolate saves. Set `scene.capture = true`, choose `game.character` (`pf` or `pm`), call `game.preset(2)`, and advance 205 steps of `game.step(1.0/60, 1)`. Press E twice, then again immediately for the overlapping exchange. Advance with `game.step(1.0/60)`, `game.refresh()` and `scene.sync_world(1.0/60, false)`. Capture after drawing at steps 33, 51, 68, 82 and 104 for worker carry, set-down, receiving hand, lift and carry. Repeat with the third E delayed beyond step 72 to see the unattended cup. The default side view uses the shop-local eye (17.22, 1.78, 1.46) aimed 15 cm above the rest point (18.895, 1.256, −0.02). Compare the same view with the original revision and record draw calls, triangles and frame times separately.

## Assembled camera verification

Run `node godot/check.mjs "$project"` for the standard native suite including the counter test. Use a regenerated project, including the new people-counter.json, traffic mesh and actor clips. For the Metal check create an output directory and run the following from the repository root.

```sh
"$GODOT" --path "$project" --audio-driver Dummy --script "$PWD/godot/tests/counter_views.gd" -- --capture-trial "$output"
```

The [20 rendered samples](../records/runs/engines/counter/) include both players from the side and the in-game camera. Steps 033, 051, 068, 082 and 104 show the worker's reach, set-down, player contact, lift and carry. The [headless measurement](../records/runs/engines/counter/wander-counter-integrated.log) found a maximum palm error of 0.501 mm. [Render samples](../records/runs/engines/counter/godot-counter-views.log) used a fixed simulation step, excluded screenshot readback and early frames and do not measure real-time play. The receiving lean is pronounced. Clothing and finger intersections cannot be ruled out between samples.

Opus checked 434 pickup locations and interrupted the exchange at 220 simulation steps for each of four timings. The manual and auto slots maintained a single payment and the same three sips. The original browser till, inventory and save slots were untouched.
