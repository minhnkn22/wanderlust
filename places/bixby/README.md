# Bixby Creek

A place on [Atum World](https://github.com/anka-ventures-labs/atum-world). Needs Godot 4.7.2 and Python 3.

```sh
$GODOT --path game        # W A S D to walk, mouse to look, H for all keys, Escape lets the mouse go
```

You begin beside the car, north of Bixby Creek Bridge in Big Sur. F gets in, and G lets it drive over the bridge by itself. Rocky Creek Bridge, its smaller sister of the same year, lies some 900 m to the north. The cars in the turn-outs stand where they stood on an aerial photograph: `sources/parked.json` lists them, `sources/people.json` the visitors beside them, and `sh sources/rebuild.sh parked` takes them over. `sources/shore.json` says where the sea breaks for the ear, and `sh sources/rebuild.sh shore` finds the shore along the drawn ground. `sh sources/rebuild.sh` makes everything in `game/data` anew from the sources, and
`sh sources/rebuild.sh scans` brings the scanned surfaces, which are not in Git. The order of work is [the engine's](atum/tools/landscape/README.md).

Metres east (x) and south (z) of 36.37125 N, 121.90275 W. Heights are in NAVD88, in which the sea stands at 0.9 m on average.

| Where | What |
| --- | --- |
| `game/` | The Godot project. `main.gd` puts the place together, `hud.gd` has the keys and what is written, `ears.gd` what is heard. `data/place.json` holds the facts of the place, `data/views.json` the fixed views |
| `game/addons/anka_world/`, `atum/` | The engine, its tools and its rules, pinned by `atum.lock.json` |
| `tests/` | Tests and `checks.json`, the list of them |
| `sources/` | What the place was built from: the map with its rules and corrections, heights, measurements |
| `CREDITS.md` | Every source with its licence |
| `STATE.md` | Where the work stands |

Take a newer engine with `git -C ENGINE fetch` and `python3 engine.py update ENGINE SHA`, then run the checks in
[AGENTS.md](AGENTS.md). Make a Mac app with `python3 atum/tools/play/package_mac.py game build/app --version 0.1.0`. It puts `NOTICES.txt` with every
credit beside the app: pass both on together.
