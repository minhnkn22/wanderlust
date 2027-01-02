# A player at arm’s length

Use the lighter one-draw standing and seated people for passers-by. For one person seen from immediately behind or from their own eyes, add a node and call it after the physics and suspension have moved.

```gdscript
var you = preload("res://addons/anka_world/people/player.gd").new()
add_child(you)
if not you.open("res://assets/people/players/pf"): return
you.step(0, {"how":"foot", "at":spawn})
var parts = you.warm()  # draw all of these together in the frustum behind the loading screen
you.step(dt, {"how":"foot", "at":feet, "speed":speed, "running":running, "lift":lift, "load":bend, "floor":height})
you.step(dt, {"how":"car", "at":car.global_transform, "car":car, "wheel":car.rim_angle(car.wheel_angle), "seen":"headless"})
you.step(dt, {"how":"seat", "at":seat})
you.step(dt, {"how":"astride", "at":car.global_transform, "car":car})
```

Choose one step each drawn frame. The world frame looks down -Z, with Y up and units of metres. Its origin on foot is the ground before lift, in the car the axle frame before suspension, and for a chair the seat surface under the hips. Speed is in metres per second, lift in metres and load from 0 to 1. An optional floor callable returns world Y at a world point. The wheel input is the rim angle in radians, positive left. The driving clip is fitted to the wheel, seat and pedals of the Model Y. A different cabin needs another fit. A first-person head casts its shadow. Use "shadow" to hide the entire figure while keeping its shadow. The next step restores the selected view after warm-up.

The GLB retains constant tracks, including the fingers, so a new clip restores what the old one turned. Walk and run keep the same phase, timed by actual metres. A two-link solve holds the toe in world space through stance and lets the heel roll. On stopping, the travelling shoe lands before the stance foot comes in. Feet alternate when turning in place. The recorded poses face +Z, so the root turns half a turn. The 43 cm seat, stride lengths and actor scale are from the bake. A change over 60 cm in one frame resets foot contact. This is for ordinary walking ground, with height correction limited to 22 cm.

Astride fits the sheet hip, foot and grip points to the current Rocketbox skeleton every frame. Supply a car for suspension and fork rotation, or pass a `rider` dictionary directly for a fixed frame. Pass `pillion: true` with a car whose sheet has a pillion. The pose uses four two-link solves and the hand span, bar direction and tube offset from the crowd pose builder. Hand-only seats use the supplied wrist targets. The hands and feet stop at anatomical reach. The pose has no mount transition or physical fall. See the [Ride handoff](../streets/README.md#changing-vehicles-on-foot). For `people/controller.gd` and `people/actor.gd`, use [Two wheels](README.md#two-wheels-astridegd-seatgd-boardinggd) (`people/astride.gd`) instead.

## Other colours

`you.dress(sheet, colours, feel)` gives skin, hair and clothes other colours and keeps the folds and the shading of the scan. Masks say which part each spot of a picture belongs to, up to four parts in a picture. The comment in `player.gd` has the exact shape. Colours are parameters of two shaders (`looks.gdshader` for body and head, `looks_strands.gdshader` for loose hair), so a change costs no new shader, draw or download. Call `dress()` again after `open()` has brought another figure. `you.glow(light, from)` lights a dressed figure from one side without a lamp, for a room with baked light. Pass `"spin"` in a foot frame to turn the figure on the spot, as on a turntable. `tests/anka_looks.gd` checks all three. Wanderlust makes its masks with `sources/people/looks.py`.

## Bake and rights

Use the studio's Rocketbox bake at revision 0323107c990dad7dc67b101055c0314f77f1eabf. Run `node godot/people.mjs DATA` in the source checkout with its locked dependencies. It copies the edge-extended hair colour from the checked-in godot/people/maps. The source tree keeps the masters in `src/assets/rocketbox`, motion and hashes in `godot/people`, the fitting in `src/cabinBody.js` and `src/hold.js`. Each player.json records SHA-256 of the actual inputs to the final conversion. From the engine root with Python and Pillow 13:

```sh
python3 tools/people/player.py DATA assets/people/players pf pm
godot --headless --script tests/anka_player.gd
godot --rendering-method forward_plus --resolution 640x400 --script tests/anka_player_views.gd -- /absolute/path/sheet.jpg pf
```

The skin and authored recordings are reused with the [Microsoft MIT notice](../../../assets/people/players/CREDITS.md). Include it even if the game exports only the binary files and JSON. No new runtime library, online service or editor import. The earlier still drivers lack leg and finger motion. The full custom skin and hair shader is for Forward+. This version uses the engine picture reader, standard lit materials, tangent-space normals and alpha cutouts with colour extended into the transparent area. Four colour draws including the contact patch, at most two pictures per material, plus any shadow passes the host enables. A warm-up needs a real draw with the same light variants as play. The host records its own web shader list.

## Getting in and out

Use "in" or "out" for 1.56 s, with the same car, frame and wheel as for "car". Switch on the signal `finished(how: String)`. Call `cut()` to take the final pose and shut the door immediately. Both paths signal once. While crossing, leave car.doors to the figure and disable the ride's independent door timer. The player uses the previous foot frame at entry. For exit, pass an optional `landing` Transform3D at the chosen safe place to stand. The end correction accommodates a landing within one metre of the captured one. Farther away or on the other side of the car, use the host's immediate transition. The host owns the approach, collision checks, saving, and the decision whether a transfer is possible.

The two directions have separate recordings. Each row is car-local X, Z, yaw, standing share and door opening. The shared clock interpolates both the door path and the recorded pose. The spring contribution rises as the body sits down. On a turned wheel only the upper body eases into the current grip. The parked, level, left-hand-drive Model Y is the tested fit. Hands may lose contact when the ground or landing differs from the recording. A hand grip is calibrated to a particular rim, and the seated pose to a 43 cm chair. Change the source fit and re-bake for a substantially different vehicle or posture.

The view test also writes a sheet of the other figure and door samples beside each sheet. Use the first sheet's figure when measuring memory. Its baseline precedes loading the car and its mirror viewports.
