# The sixth round of the engine under California

Started 2 January 2027. Atum World from `265a36eb` to its sixth round, `c9161146`, and on to the fixes that this comparison brought about (pull request 155 there). One system at a time; what is worse than ours stays ours.

## 1. The pin alone

Nothing of the game changed. It compiled, and ten of the 64 checks had passed (`trip`, `pull_in`, `saves`, `fort_point`, `start`, `streets_solid`, `crossing`, `road_ahead`, `roadside`, `story`) when the run was stopped: the engine had moved on by then, so the whole list runs on the final state instead.

## 2. What the engine had worse than we

Found by reading both side by side and measured in the engine's own tests, each seen failing first. All seven are fixed in Atum World, not here.

| Where | What one would have noticed |
|---|---|
| `onward/corridor.gd` | A fast car, or one that stopped behind the circle, stayed at the end of a road for good |
| `audio/place_sound.gd` | The café as loud through closed windows of the car as through open ones |
| `audio/place_sound.gd`, `bed.gd` | Walls taken off twice: the street almost silent from the bed by the window |
| `audio/acoustics.gd` | On a page no wall made anything duller, only quieter: streamed sound was taken for samples. Found in Chrome |
| `streets/driver.gd` | With a speed held, the car went on after it had arrived by itself |
| `interior/rooms.gd` | A house built in one frame, though asked to do it gently |
| `interior/rooms.gd` | The eye went into the wall over a door, as no scene could say where that is |

## 3. What is the engine's now

| Ours before | Now | Lines less here |
|---|---|---|
| `story/approach.gd` | `streets/parking.gd` `approach_before()` | the whole file |
| + and -, the pedal that holds a speed | `streets/driver.gd` `nudge_cruise()`, `set_cruise()`, `cruise_hold` | 25 |
| The search for a bay in three circles, `story/pilot.gd` | `ride.pull_in(…, {"progressive": true, "max_bay_distance": …})` | 7 |
| Which charger to stop at, `journey.gd` | `streets/wayside.gd` `ahead()` | 55 |
| Bringing over trips of the older games, `older.gd` | `Keep.import_legacy()` | 10 |
| Rooms and the sounds of a place, `story/heard.gd` | `audio/acoustics.gd` rooms and `place_sound.gd` `setup_venue()` | 45 |
| Where a road leads over into the next, `story/through.gd` | `onward/corridor.gd` | 40 |

New for the player: what sounds in another room, or in a house while one stands in the street, is behind a wall now. The kitchen's fridge was as loud through the bedroom wall as beside it. A bay that somebody else takes while the car rolls up to it is exchanged for the next free one. Of two older trips the newest is brought over, whichever game it is from.

Two settings differ from the engine's. `gap_wait_max` is 0: a car that waits for a gap waits until there is one, as nobody would tell it to try again. Ducking after a loud blow is off.

## 4. What stays ours, and why

- **The houses** (`story/shell.gd` and the scripts of the two places). `interior/rooms.gd` would change nothing that one sees and risks what one does see: the lights, doors and walls of both were matched by eye.
- **Loading ahead and the black frame** (`story/through.gd` `ahead()`, `story.gd`). The engine's corridor wants two places in memory at a time. A telephone's browser does not have that much.
- **`older.gd`'s steps from version 1 to 2.** They go through the engine's `Keep` as they are; numbered steps would say the same in more lines.
- **The cues along the road.** The engine's ask for a plain distance, ours for a moving origin.

