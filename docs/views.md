# Views and the player's figure in the story

Asked for by the owner on 28 December 2026: "changing views? nothing? Why do we suddenly have forced 1st person perspective actually?" Until then a second view of the car lay on V, named only in the list of all keys, and on foot there was no other view and nobody to see.

| Where | Views, by C or V | First |
| --- | --- | --- |
| In the car | Chase, wide, hood, driver's seat, as in the older browser game | Chase |
| On foot | Over the shoulder, through one's own eyes | Over the shoulder |

The screen shows the key and says the name of the view after each change. The saved game keeps both. A save from before opens in the chase view. Whoever looks round while driving gets the road back by itself after 1.6 s. In the driver's seat it stays where they look.

The cameras are Atum World's: `streets/ride.gd` for the car, `camera/shoulder.gd` for whoever walks, and `camera/sight.gd`, which tells both of them what stands round them. Distances are the older game's (`src/play.js`, `cameraMode()`), given for any car by its own length and height. The figure is `people/player.gd`: see [its notes](traveller.md). `story.gd` only says where it is and how much of it is seen: all of it, without the head from its own eyes, or its shadow alone where a wall leaves no room behind it.
