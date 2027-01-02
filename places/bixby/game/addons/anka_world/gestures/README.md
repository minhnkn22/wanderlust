# gestures

Small things that hands do while the rest of the body drives, walks or sits.

| File | Does |
| --- | --- |
| `window.gd` | The window beside whoever drives and their near arm. One key for the glass, one for the arm: a tap lays it on the sill or takes it in, held it goes out into the wind. Glass and arm never meet |
| `limbs.gd` | Turns of an arm's bones out of `gestures.bin`, laid over a skeleton that something else has just posed, and a way through several poses without a corner |
| `serving.gd` | Close the right hand on a cup or a meal, lift it, touch the lips and put it back. On foot the object stays in the hand |
| `play.gd` | Everyday keyed gestures (`talk_a`, `talk_b`, `talk_c`, `nod`, `shake_head`, `shrug`, `point`, `hands_up`, `sit_kerb`, `wave`, `arms_crossed`, `laugh`, `hold_phone`, `phone_call`, `stool`, `chair`, `lean`, `clap`, plus one-person fallbacks for `handshake`, `fist_bump`, `give`, `take`, `toss`, `catch`), smooth key interpolation, `carries` while walking, caller-supplied `sits_at`/`table_at`/`wall_at`/`wall_gap`, and `add(rows)` for game-specific gestures |
| `pair.gd` | Synchronized two-person gestures (`handshake`, `fist_bump`, `give`/`take`, `toss`/`catch`, or custom `"pair"` rows added via `add(rows)`): one shared clock, live meeting-point solve across heights/slopes/steps, chest clearance, wrist limits, atomic ownership transfer, gravity throws and gentle interruption |

```gdscript
var window := Window.new()
window.open("res://assets/people/players/pf")              # again after a change of figure
if keys.pressed(event, "car") == "window": window.press()
window.arm(keys.held("arm", "car"))                        # every frame
window.step(dt, car.speed)
car.windows[Window.pane(car.sheet)] = window.down          # audio/car_sound.gd lets the road in by itself
figure.step(dt, {"how": "car", ...})                       # people/player.gd
window.pose(figure.rig, rim_angle)                         # after it, in the same frame
if window.clear(): ride.leave()                            # else window.take_in(), and ask again
```

- The poses are fitted, not recorded: the same solver that lays the hands on the wheel puts the palm on the door's cap and the elbow over it (`godot/people.mjs CLIPS_FOLDER` in the studio's source checkout, then `tools/people/gestures.py`).
  They belong to the figure **and** to the Model Y. Another cabin needs its own. Without the file the window works and the arm stays on the wheel.
- In the wind the hand rides on two slow swings and a fine shake, more with speed. It is made up, not measured.
- The elbow moves in by up to five degrees as the sleeve passes the edge of the door. The test measures the skinned forearm against the door mesh, including full steering lock.

## Cup and food

```gdscript
const Serving := preload("res://addons/anka_world/gestures/serving.gd")
var serving := Serving.new()
serving.open("res://assets/people/players/pf") # repeat on a change of figure

# After Player.step, for the active object only. Wait for window.clear()
# before taking the other hand off the wheel. Phase runs from 0 to 1.
var cabin := car.global_transform * car.springs.body()
var holder := cabin.translated_local(Serving.CUP)
cup.global_transform = serving.pose(figure.rig, "car", "sip", phase, holder)
```

Use `"sip"` for a cup and `"eat"` for a round bun. Give the **centre** of the prop in world metres with a unit basis. Local +Y points up and +Z towards the wearer. Use the actual rest in the car's sheet if available. The defaults are the Model Y's measured cup recess and an estimated spot behind it for food. A different cabin can pass different rests. The player and the hand must use the same sprung frame.

For `"seat"` start from the bench top with local -Z facing the table. Turn the seat and prop together through any yaw. The test has a table 310 mm above the seat and centres at (0.19, 0.386, -0.40) for the cup and (0.03, 0.356, -0.42) for the meal, in seat metres. For `"foot"` the starting transform is ignored. Keep calling with phase zero between sips to carry the cup. The game owns the meshes, the clock, the servings and the decision to change hands or items.

Keep the table rests within 10 mm of these centres unless checked again. From the sampled shoulder poses and fitted grips, the shorter arm has about 14 mm of extension in reserve at the plate and 87 mm at the cup. The cup in the car is already at the limit at full steering lock (about 1 mm short at the worst angle). A farther holder needs a closer seat.

The grip is fitted to the shapes in the original studio bake (`src/refreshments.js`). The cup has a 39 mm grip radius, a lid at 90 mm above the centre and a drinking point 26 mm back from the axis. The meal has a 60 mm grip radius and the bite lies 50 mm up and 42 mm back. Both use the existing 2.9 second sip clock. The reach takes the first 15 percent. The fingers close before the object lifts at 20 percent. The rim or bite meets the live lips by 45 percent and stays there as the hand tips it. Reverse that movement to set it down.

The timing, bend and sweep are fitted estimates. Only the right arm turns. The bones never stretch. An unreachable rest can make the object jump into the hand. Test each new layout against the shorter figure and check obstacles separately. The solver does not detect other props or table edges. Finger contact is checked at estimated pad centres. Neither the bite nor a sip animates the jaw.

## Rebuild

Run the studio's existing Node 24 bake with its locked Three.js dependency. The optional final flag leaves the base actors alone.

```sh
node godot/people.mjs /tmp/actors /tmp/arms --arms-only
# In Atum World
python3 tools/people/gestures.py /tmp/arms assets/people/players pf pm
"$GODOT" --headless --path . --script tests/anka_gestures.gd
```

The original Microsoft Rocketbox figures and their right-hand skeletons supply the lengths. The existing grasp solver fits separate grips for the natural driving size and the height used on foot and at a table. Each file is 13,684 bytes, up 2,232 per figure. No additional picture, draw or shader is needed for the movements. The props themselves are supplied separately.

## Keyed gestures

`play.gd` extends [the shared player](../people/gestures.gd) so the person and callers here use the same table without a circular dependency. It holds everyday keyed gestures authored once for a 1.8 m reference body (`WROTE`) in +X left, +Y up, +Z ahead coordinates, and interpolates positions, directions, scalars and `people/wrists.gd` finger shapes smoothly between keys.

```gdscript
const Play := preload("res://addons/anka_world/gestures/play.gd")

Play.add({"salute": {"walk": true, "keys": [[0.0, {}], [0.35, {"R": Vector3(-0.14, 1.60, 0.14), "Rp": Vector3(0.4, -0.8, 0.3), "Rh": "flat"}], [0.9, {}]]}})
var act := Play.play("hands_up", 3.0)       # null if unknown
act.step(dt)                                # call once per tick; set act.ends = true to break off (eases out in EASE_OUT = 0.38 s)
var pose := Play.pose(act.one, act.t)       # interpolated targets, directions, finger shapes and weights (Lw, Rw)
var share := act.share()                    # smooth 0..1 blend weight scaled by act.much
```

- **Registering game gestures.** Call `Play.add(rows)` to register game-specific gestures into the shared table. Passing an id that already exists emits a warning and keeps the existing entry unchanged. Mark a row `"carries": true` to keep it running while walking even with an indefinite hold (such as carrying a tray). Set `"table": height_m` on `"to": "table"` rows or `"wall": true` on lean rows so the caller's `Controller.table_at`, `wall_at` and `wall_gap` (all `NAN` by default) override the authored geometry.
- **Cost and limits.** Pure GDScript interpolation with no extra nodes, draws or shaders. `play.gd` produces pose dictionaries and blend weights; the character controller applies them to the spine, head and `people/wrists.gd` and maps `"chest"`, `"head"`, `"root"`, `"table"` and `"knees"` target spaces. Story, prop and venue-specific gestures stay in the game and are registered through `add(rows)`. Checked in `tests/anka_person_talk.gd` and `tests/anka_gestures_two.gd`.

## Two-person gestures

`pair.gd` coordinates two `People.Controller` characters on a single clock for `handshake`, `fist_bump`, `give`/`take`, `toss`/`catch`, or any custom row registered through `Play.add(rows)` with a `"pair"` specification. Everything is off until a game constructs `Pair` and calls `start()`.

```gdscript
const Pair := preload("res://addons/anka_world/gestures/pair.gd")

var pair := Pair.new()
if pair.start("give", giver, taker, {"thing": parcel, "distance": 0.90, "world": stage}):
    # Each tick while pair.active():
    pair.prepare(dt)    # optional: steps standing partner(s) closer and faces them during approach
    giver.step(dt)
    taker.step(dt)
    pair.step(dt)       # shared clock, live meeting-point IK, wrist limits, transfer / gravity flight
else:
    print("Refused: ", pair.reason)   # e.g. "too_far", "out_of_reach", "hands_busy", "not_facing"
```

- **Meeting point and reach.** Solved every tick from both live post-lean shoulder positions as the closed-form projection into the intersection of both arms' comfortable reach spheres, pushed outside both torso boxes and settled so palms meet within 1 cm after `Wrists.limit()`. Works across different body sizes, slopes, steps, seated partners, left/right hands and one-handed carrying. If they cannot reach from where they stand, standing partner(s) step closer (`step_closer := true` by default) or `start()` refuses with a clear `reason` without modifying any bones.
- **Caller-supplied distances and heights.** Pass `distance`, `a_hand`/`b_hand` (`"auto"`, `"left"`, `"right"`), `thing`, `step_closer`, `max_approach`, `can_move_a`/`can_move_b`, `gravity`, `arc_height`, `world` and `ground` in `opts`. Seat, table and wall heights come from `Controller.sits_at`, `table_at`, `wall_at` and `wall_gap`.
- **Ownership and throws.** In `give`/`take`, `thing` transfers atomically in one step via `Controller.release()` + `Controller.hold()` so it is in exactly one hand before and after. In `toss`/`catch`, `thing` leaves the thrower's live palm on the release tick, follows real ballistic gravity (`p0 + v0 * tau + 0.5 * g * tau^2`), the catcher looks at it in flight, and it lands in the catcher's hand at catch.
- **Interruptions.** Walking off, being hit (`pair.interrupt(who, "hit")`), a scene starting another gesture or seat, or freeing a partner ends the interrupted person's contribution and lets the other partner ease out smoothly over `EASE_OUT` (0.38 s). An object interrupted mid-flight keeps falling under gravity to `ground` and never hangs in the air.
- **The thing.** It keeps its size and the way it was turned when it leaves a hand, and comes to lie in the next one within 0.28 s. What a game set as its `transform` before `Controller.hold()` is how it lies in every hand. If the hand that should take it has something by then, a gift stays with the giver and a throw falls to the ground.
- **Whoever walks away is let go.** `prepare()` moves a person only while nobody else does: 0.10 m of their own way, not towards the other, ends it with `interrupted_walk`. For somebody whose place the game sets each step, such as a player, pass `can_move_a := false` or walk them there yourself. One `Pair` does one thing at a time and answers `busy` until what flies has landed. It does not know of other pairs with the same person.
- **Cost.** On the shared Linux build host (4 alternating turns × 1,200 headless ticks at 60 Hz on two 1.0-scale fixture bodies): two idle controllers took `531.8–651.9 µs/step`; adding an active `Pair` handshake took `1,151.7–1,809.9 µs/step` total (`554.4–775.5 µs/step` for `pair.step()` alone, including live torso/reach solving, arm IK, wrist limits and post-limit palm settlement for both bodies). Measured on a shared machine with noisy load; not measured on M2 or a phone.
- **Limits.** Approach walks straight toward the partner on `floor_at` with no obstacle pathfinding—games with obstacles between two people should walk them into range first or pass `step_closer = false`. Ballistic toss does not raycast ceilings or walls mid-flight. Expects upright, unscaled `People.Controller` roots with Godot humanoid bone names. Checked in `tests/anka_gestures_two.gd`.
