# gestures

Small things that hands do while the rest of the body drives, walks or sits.

| File | Does |
| --- | --- |
| `window.gd` | The window beside whoever drives and their near arm. One key for the glass, one for the arm: a tap lays it on the sill or takes it in, held it goes out into the wind. Glass and arm never meet |
| `limbs.gd` | Turns of an arm's bones out of `gestures.bin`, laid over a skeleton that something else has just posed, and a way through several poses without a corner |
| `serving.gd` | Close the right hand on a cup or a meal, lift it, touch the lips and put it back. On foot the object stays in the hand |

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
