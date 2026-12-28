# Views and the player's figure in the story

Asked for by the owner on 28 December 2026: "changing views? nothing? Why do we suddenly have forced 1st person perspective actually?" Until then a second view of the car lay on V, named only in the list of all keys, and on foot there was no other view and nobody to see.

| Where | Views, by C or V | First |
| --- | --- | --- |
| In the car | Chase, wide, hood, driver's seat, as in the older browser game | Chase |
| On foot | Over the shoulder, through one's own eyes | Over the shoulder |

The screen shows the key and says the name of the view after each change. The saved game keeps both. A save from before opens in the chase view. Whoever looks round while driving gets the road back by itself after 1.6 s. In the driver's seat it stays where they look.

The cameras are Atum World's: `streets/ride.gd` for the car, `camera/shoulder.gd` for whoever walks, and `camera/sight.gd`, which tells both of them what stands round them. Distances are the older game's (`src/play.js`, `cameraMode()`), given for any car by its own length and height. The figure is `people/player.gd`: see [its notes](traveller.md). `story.gd` only says where it is and how much of it is seen: all of it, without the head from its own eyes, or its shadow alone where a wall leaves no room behind it.

F near the car takes them the last steps to the driver's door and through it, in 1.6 s with the door in their hand. Whoever steers, brakes or walks on meanwhile is through at once. From the other side they walk round the car, by the end that is free and nearer. Where no way leads round, and where somebody has to get out on that side, it is a cut as before. `8` lets the other of the two travellers take the trip, and the saved game remembers who it is. Through their own eyes on foot nobody sees their own body, only its shadow: looking down one had looked into the collar. At the wheel one sees the arms and hands.

The first page built with them (28 December, 12:32) had nobody in it: `tools/story_web.py` names every folder that goes into the page, the figures' was not among them, and the game fell back to the eyes without a word. All 60 checks in Chrome passed. The checks now ask for somebody to be there, go through every view, and a missing figure is an error on the page.

The second page (`v-bc28ceaaaaae`, the same afternoon) shows both travellers, the boarding and all four views in Chrome: 34 story and 31 Highway 1 checks, 16.7 ms a frame, no errors. Known and left: a car parked against a wall has the chase view close over its rear window. It opens on pulling out.

A jump by `N` or `T` within a town sets the car down in the lane nearest to the stop, facing the next one, behind the curtain. A stop with a parking bay of its own is entered as before.

Checks: `"$GODOT" --headless --path game --script ../tests/traveller_breaks.gd` from places/bixby interrupts the traveller in every way that a review found: jumps on the way to the door and half through it, another view meanwhile, keys under the list of stops, a wall and a car behind them, a save out of the middle.
