# gestures

Small things that hands do while the rest of the body goes on with something else: a window opened, an arm on its sill or out in the wind.

| File | Does |
| --- | --- |
| `window.gd` | The window beside whoever drives and their near arm. One key for the glass, one for the arm: a tap lays it on the sill or takes it in, held it goes out into the wind. Glass and arm never meet |
| `limbs.gd` | Turns of an arm's bones out of `gestures.bin`, laid over a skeleton that something else has just posed, and a way through several poses without a corner |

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
- Measured by `tests/anka_gestures.gd` on the drawn skin: the hand lies within 8 mm of the cap, nothing goes deeper than 11 mm into the door on the way at small turns of the wheel and nothing through the glass, the hardest pull of
  the arm is about 1 g. At full lock the man's sleeve brushes 37 mm through the cap while it goes over.
- 11 kB for each figure and no picture, no draw and no shader.
