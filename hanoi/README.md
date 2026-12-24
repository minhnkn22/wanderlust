# Hanoi

A place on [Atum World](https://github.com/anka-ventures-labs/atum-world). Needs Godot 4.7.2, Python 3 and Node.

```sh
PYTHON=python3 GODOT=godot ENGINE=../../atum-world sh tools/all.sh   # everything from sources/, about six minutes on one core
$GODOT --path game                                                   # ? shows every key, F gets in and out, G drives there by itself
```

**On a phone or another computer.** A computer with a real graphics card, such as a Mac mini, plays it and sends the picture. On that computer, in this folder, after `tools/all.sh`, with
Node 22 and ffmpeg (`brew install node ffmpeg`):

```sh
GODOT=godot node atum/tools/play/stream/serve.mjs game --name "Ocean Park" --share 75 --touch "F:In and out,G:Drive for me,T:Where to,C:Camera,L:Later,Space:Brake" --home ~/ocean-park-saves
```

Then open http://127.0.0.1:8010 there, and with `?numbers` behind it to read the frame rate. For other machines of yours put Tailscale before it: `tailscale serve --bg --https=8450 http://127.0.0.1:8010`, and add
`--host NAME.TAILNET.ts.net` to the command. Never on the open internet. If it is slow, add `-- --cheap` at the end.

`data/town` and `data/finish` are made by that script and are not in the repository. An older `game/data/town` without its maker's mark stops the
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
