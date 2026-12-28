# Small actions of the hands

The owner's words, 29 December 2026: opening the window, an arm out, coffee, eating and ordering, as the Three.js game had them, back in the Godot story. This is what was found, what stands and how to go on. Stopped at a checkpoint on 29 December 2026.

## Where it stands

| Step | State |
| --- | --- |
| 1. Window and arm | Plays by the headless test. **Nobody has seen it yet:** no picture on the desktop or in Chrome, no frame time measured |
| 1. The sea through the window | Wired and tested by numbers, never listened to |
| 2. Drinking and eating | Not begun. Findings below |
| 3. Ordering, seat, cup to the car | Not begun. Findings below |
| Second use in another car or in `godot/malibu` | Not begun |

## Keys and words

- **J**: window down, window up. With the arm out, J takes the arm in first.
- **K**: a tap lays the arm on the sill (and opens the window first), another takes it in. Held, the arm goes out into the wind; let go, it returns to the sill. One key, since both are the same movement carried further.
- **F** with the arm out: arm in, then the door. A saved game keeps the window and the arm (`hands` in the snapshot); one without that key opens with the window shut.
- Free for the next steps: Q order, 3 eat, 4 sip. E is "use" already and should also sit and stand.
- Action names are `window, arm, eat, sip, order, sit`. `hands.answers(word)` answers `window_open` and `arm_out` now. Still to come: `sipped, ate, ordered, seated_at_table`. A page reads the same from `storyState.hands`.

## What lies where

| What | Where |
| --- | --- |
| When hands do something in the story | `places/bixby/game/story/hands.gd`, called from `story.gd`; keys in `story/hud.gd` |
| Window, arm, their pace and the laying over a driving figure | Atum World `addons/anka_world/gestures/` (`window.gd`, `limbs.gd`, README), branch `feat/hands` |
| Poses of the arm, 11 kB a figure | `game/assets/people/players/{pf,pm}/gestures.bin`, cut by Atum World `tools/people/gestures.py` |
| Where these poses are made | `node godot/people.mjs DATA APART`: `raised()` and `outside()`. Without `APART` nothing changes; with it, the ordinary figures came out byte for byte as before. Needs `node_modules` |
| Sound of road and wind through an open pane | was in the engine already: `audio/car_sound.gd` reads `car.windows` |
| The sea | `story/heard.gd` `_sea()` with the engine's `audio/coast_sound.gd`. A road's stretches bring `shore.json`; Santa Monica's is made by `sources/streets/sm/surf.py` from the surveyed bed (5 kB) |

The old game: `src/rituals.js` has the timelines (a coffee sip: taken from 0 to 0.145, back from 0.88), `src/refreshments.js` the cup and the snack rack, `src/hold.js` the fingers and arms, `src/cabinBody.js` the places in the car. The older Godot game has the same in `godot/malibu` (`game.gd`, `people.gd`, `dashboard.gd`, `foley.gd`).

Movements: all arm poses are solved by `src/hold.js` in the car's own metres, over the figure's driving clip. They are not recorded motion. The figures and their clips are Rocketbox's (see the credits beside them). The bake also has IdleCup, IdleSip, WalkCup, RunCup, SitCup, SitSip and Pickup, which the story's figures do not carry yet.

## Going on

1. In a fresh worktree run Godot's `--import` first, through `heavy.sh`; the story's folder has no `.godot` otherwise.
2. Look at step 1, ten pictures a second, from the driver's seat and from the left, both figures, by day, on the desktop and in Chrome. The sill lies 60 to 70 degrees left of straight ahead: whether one sees the arm without turning the head is open. If not, a short glance to the left is the idea.
3. Step 2. The old DriveSip moves the cup before the hand has reached it. Bake a new line: reach, close, lift straight out, mouth, tilt, back, open, wheel; the right arm only, over the live wheel, and the left hand back on the wheel first. Keep the cup in the hand's own frame. Bites and sips go through `per_portion` in `journey/trip.gd`, which has them already.
4. Step 3. `journey.gd` `pay_order()` applies a whole meal at once today; it should hand over portions instead. The counter, the seat and the order point are anchors in `data/venues/sm_bubueys.json`, so another café needs only data.
5. Then the second use, the engine's `tests/run.sh` and the story's other tests.

## Known

- At full lock the man's sleeve brushes 37 mm through the cap of the door on its way out. At rest and at small angles it is 11 mm at most, and no arm meets the glass.
- The first download grows by some 30 kB. Not measured on a built page.
- Nothing is needed from `addons/anka_world/people` so far. Step 2 would want a way to lay an arm over Idle, Walk and Sit; `limbs.gd` does it on `player.rig` from outside.

## Checked

`tests/hands.gd` (22 checks, half a minute), `tests/saves.gd` (58), Atum World `tests/anka_gestures.gd`. These ran headless and before the import, so scenes with pictures in them were missing. **Not run:** the rest of the story's tests, the engine's whole suite, any picture, any page.
