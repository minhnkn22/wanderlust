# The screen of the Godot game

The older browser game looked better to the owner than the new one although its houses were boxes. Much of that was on the glass: a map, a speedometer, a guide with photographs, a status bar and
one hand in the type. The Godot game had lines of white text. Since 27 December 2026 it has the older game's panels again.

| Panel | Shows | Comes from |
| --- | --- | --- |
| Status bar | Hour, food, water, comfort, rest, battery, purse | `game.gd` |
| Buttons | Camera, autopilot, travel, sound, photo, pause, controls. Each calls the key it stands for, so there is one way for a thing to happen | `hud.gd`, `listen` |
| Cue | The next stop and how far, in miles and feet, or how the charging goes | The destination |
| Map | The highway, way ahead and way behind, sea, beach, 2,674 parts of measured houses, 868 streets and paths, parks, stops, the car when one walks | `data/chart.json`, written by `godot/chart.mjs` |
| Guide | A story and a photograph of the place, and how many places one has been to | `data/guide.json`, written by `godot/guide.mjs` |
| Speed | Speed, gear, how much of the car's speed is used | `motor.gd` |

The panels are Atum World's (`addons/anka_world/interface/`), which knows nothing of Malibu (pull requests 90 and 91 there). `godot/malibu/hud.gd` lays them out for 1280 by 720, scales them with the window and hands them values.
Nothing is fetched while one plays: the older map asked a server for its tiles.

## What is measured, what is inferred

- The road on the map is the road one drives, to a metre. It goes on 4 km beyond each end by the older game's line, so that it does not stop on the map.
- Houses: the outlines of `regions/malibu_fronts` and `malibu_hillside`. Streets, paths and parks: OpenStreetMap, the same rows as the browser's map. The credit stands below the map.
- The shore is the older game's survey. Beyond it, west and east, the sea keeps its last distance from the road: inferred.
- Five stories out of the older guide's 56: Malibu, Highway 1, the dune trail, the pier, Surfrider Beach. One sentence about fishing is left out, since nobody can fish here yet. The photographs are
  from Wikimedia Commons under free licences, with author and licence on the card and in `NOTICES.txt`. `guide.mjs` refuses one that is not free, and a story that names a key.

## How it behaves

- The keys for driving, walking and sitting show themselves for the first twenty seconds of each. After that they are behind "Controls". Reverse always shows its keys.
- Whoever folds the guide keeps it folded, and the places seen are kept, in `user://malibu-one-guide.cfg`. That belongs to the device and not to a trip.
- Tab hides everything, as before. A pause shows all keys and hides map, guide and speed.

## Check

`godot/tests/panels.gd` runs with the suite: eight moments of play in which no panel may lie on another or leave the window, the way ahead goes up on the map in both directions, each story is told where
it belongs, buttons do what keys do. With a folder it also takes the pictures.

The fonts are resources that need no import, so tests and build machines can draw words in a fresh copy.

What the panels cost in a browser: `KEYS=g SWAP=Tab node godot/tests/browser/try.mjs PAGE OUT 50` tells the length of a frame with and without them in turn. Both are 33 ms at 2940 by 1660 on an M2.

## Not done

- No touch controls. The buttons work with a finger, driving does not.
- The older game's Directions, its large map, its studio before the trip and 51 stories come with the whole trip: [end-to-end](end-to-end.md).
