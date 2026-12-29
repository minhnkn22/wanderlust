# Coffee, breakfast and an open window

## Playing the stop

At Bubuey's, walk up to the counter. **Q** or the context action **E** pays for a Mushroom Mocha and Small Fry sandwich. Tax and tip bring the bill to $20.13. Returning to the counter remembers the payment. The food and water gauges change when the character bites or sips.

Press **E** alongside a free picnic bench. The furniture defines the seat, facing and tabletop height. The menu stays with the player. **3** eats a portion and **4** takes a sip. A reach takes 2.9 seconds. Contact at half time spends exactly one portion. **E** stands, or walk away. Return to the car with **F** and any remaining drink sits in the cup holder.

A save records remaining portions and the seat's key in the venue. When the tables stream in after the player, the same seat can be found again. Walking away cancels the wait. A removed or occupied seat leaves the player standing by the table. Closing the page during a gesture keeps the last completed bite.

## On the road

- **J**: window down, window up. With the arm out, J takes the arm in first.
- **K**: a tap lays the arm on the sill (and opens the window first), another takes it in. Held, the arm goes out into the wind; let go, it returns to the sill. One key, since both are the same movement carried further.
- **F** with the arm out: arm in, then the door. A saved game keeps the window and the arm (`hands` in the snapshot); one without that key opens with the window shut.

The page reports `window_open`, `arm_out`, `sipped`, `ate`, `ordered` and `seated_at_table` under `storyState.hands`. The ride takes the left arm in before the right arm lifts a drink.

## What lies where

| What | Where |
| --- | --- |
| When hands do something in the story | `places/bixby/game/story/hands.gd`, called from `story.gd`; keys in `story/hud.gd` |
| Window, arm, their pace and the laying over a driving figure | Atum World `addons/anka_world/gestures/` (`window.gd`, `limbs.gd`, README), plus `serving.gd` and `props/carry.gd` |
| Poses of the arm, 13.7 kB a figure | `game/assets/people/players/{pf,pm}/gestures.bin`, cut by Atum World `tools/people/gestures.py` |
| Where these poses are made | `node godot/people.mjs DATA APART`: `raised()` and `outside()`. Without `APART` nothing changes; with it, the ordinary figures came out byte for byte as before. Needs `node_modules` |
| Sound of road and wind through an open pane | was in the engine already: `audio/car_sound.gd` reads `car.windows` |
| The sea | `story/heard.gd` `_sea()` with the engine's `audio/coast_sound.gd`. A road's stretches bring `shore.json`; Santa Monica's is made by `sources/streets/sm/surf.py` from the surveyed bed (5 kB) |

The old game: `src/rituals.js` has the timelines (a coffee sip: taken from 0 to 0.145, back from 0.88), `src/refreshments.js` the cup and the snack rack, `src/hold.js` the fingers and arms, `src/cabinBody.js` the places in the car. The older Godot game has the same in `godot/malibu` (`game.gd`, `people.gd`, `dashboard.gd`, `foley.gd`).

Atum World provides the two licensed Rocketbox players, steering and seated clips, finger poses and arm fitting, the drink and sandwich meshes, and the portion ledger. Both gesture files are 13,684 bytes each. The movement is solved from the existing hand and cabin rig. The characters' credits travel with the models. Cup, lid, bun and reach timing are estimates. The game supplies the counter price, picnic table placement, action labels and sounds.

## Regenerating and checking

After the town's `plants.py place` and `homes.py` steps, run `python3 sources/streets/sm/court.py` from `places/bixby`, then repeat with `--check`. The court, yard and café have their own planting. This removes duplicate LiDAR interpretations underneath the sails and canopies. Both rendering and collision read the same corrected data. The first meal view showed a bush covering the table, and the check caught two trunks and four low cells in the earlier survey. The combined town pass removed twelve conflicting trees and four low cells.

Run `hands.gd`, `servings.gd` and `trip.gd` with Godot headless against the story project. The controls, ordering and partial save tests use isolated storage. To inspect the movements, run
`godot --disable-render-loop --path game --script ../tests/serving_views.gd -- OUT [pm] [small] [motion]`.
The default captures the meal, the driver's side and a sip in the car. The motion option captures ten poses per second.

The prior driving checks found the man's sleeve could brush through the door cap by 37 mm at full lock. The figure does not touch the glass. The native Malibu project keeps its original gesturing code until its cabin and rig have been checked against these clips.

## A bite followed by a sip

You can press **4** before the hand finishes bringing the sandwich back to the table. The drink waits until that gesture ends. Repeated presses during the same gesture still request one drink. Leaving the stop or restoring a save clears the pending action. The portion counts only at contact. The reverse sequence works the same way.
