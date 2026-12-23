# Hanoi

A place on [Atum World](https://github.com/anka-ventures-labs/atum-world). Needs Godot 4.7.2, Python 3 and Node.

```sh
PYTHON=python3 GODOT=godot ENGINE=../../atum-world sh tools/all.sh   # everything from sources/, about six minutes on one core
$GODOT --path game                                                   # ? shows every key, F gets in and out, G drives there by itself
```

`data/town` and `data/fronts` are made by that script and are not in the repository. An older `game/data/town` without its maker's mark stops the
script: delete that folder first.

| Where | What |
| --- | --- |
| `game/` | The Godot project. `main.gd` holds the town, the light and the hour, `place/` one script for each kind of thing |
| `game/data/` | The facts and choices: `place.json` (hour, latitude, air), `life.json` (who drives and walks), `driving.json` (the player's car and its goals), `surfaces.json`, `green.json`, `furniture.json`, `fronts.json`, `views.json` (the fixed views) |
| `game/addons/anka_world/`, `atum/` | The engine, its tools and its rules, pinned by `atum.lock.json` |
| `tools/` | From the map to the game. `all.sh` runs them in their order |
| `tests/` | Tests and `checks.json`, the list of them |
| `sources/` | What the place was built from: the map with its rules and corrections, heights, measurements, layouts of number plates |
| `CREDITS.md` | Every source with its licence |
| `STATE.md` | Where the work stands |

Take a newer engine with `git -C ENGINE fetch` and `python3 engine.py update ENGINE SHA`, then run the checks in
[AGENTS.md](AGENTS.md). Make a Mac app with `python3 atum/tools/play/package_mac.py game build/app --version 0.1.0`.
