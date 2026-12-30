# Hanoi

A place on [Atum World](https://github.com/anka-ventures-labs/atum-world). Needs Godot 4.7.2, Python 3.12 to 3.14 and Node.

```sh
PYTHON=python3 GODOT=godot ENGINE=../../atum-world sh tools/all.sh   # everything from sources/, about nine minutes. try.json names the Python packages
$GODOT --path game                                                   # ? shows every key, F gets in and out, G drives there by itself
```

[Checking Ocean Park 1](tests/ocean_park.md) covers the registered cameras, measured sites, shore visitors and the optional local character library.

## Try it on a Mac

Once, what a Mac lacks, with [Homebrew](https://brew.sh):

```sh
brew install --cask godot
brew install node python@3.13
```

Then in this folder:

```sh
sh tools/try.sh numbers   # first this: it measures and closes
sh tools/try.sh           # then this: it plays
```

The first time it fetches what it needs, Atum World included, into `build/`, makes the place, about ten minutes, and packs its pictures for the graphics card, about ten more. We measured both on a busy server, not on a Mac.
It needs the internet for that first time only. To make it all again, delete `game/data/finish`.

When it plays, the VF 7 stands near the Sapphire towers. It begins with the **middle** quality, which is meant for an M2. `sh tools/try.sh full` and `sh tools/try.sh cheap` are the others.

1. **F** gets in, **G** lets the car drive by itself, **T** chooses where to: the salt lagoon is the whole showcase. **C** changes the camera, **Shift L** makes it an hour later, **?** shows every key.
2. **I** shows numbers in the top left corner. The first is pictures a second, over the last second. 60 is as smooth as this screen gets, 30 is good for a slow drive, under 25 one feels it. "Slowest" is the longest single picture: over
   100 ms is a jerk one sees. Then what is drawn, picture + shadows, and the memory on the card. That and the game itself share the 8 GB of the Mac.
   **If the town looks soft** while the writing over it is sharp: in middle quality it is drawn with at most 1,080 lines and made larger to the window, in cheap with 900. `godot --path game -- --middle --every-line` draws every line, which
   can be four times the work on a Mac's screen. A smaller window is sharp as well.
3. `sh tools/try.sh numbers` measures the drive by day and by night in middle quality without anybody playing, about two minutes, and writes `numbers.txt` in this folder.

**Tell us:** `numbers.txt`, which quality you kept, and where it jerked or looked wrong: **P** saves a picture in Pictures. Nobody has run this place on a graphics card yet. All we know is counted on a computer without one: some
2 GB of memory, and the triangles in STATE.md.

**In a browser, on a phone or another computer.** It does not run in the browser: a computer with a real graphics card, such as a Mac mini, plays it and sends picture and sound. Once on that computer `brew install ffmpeg`, and [Tailscale](https://tailscale.com) on it and on whatever you
play from. Then in this folder:

```sh
sh tools/try.sh browser
```

It says which address to open, here and on your other devices, and the one command that Tailscale needs once. One plays, the others watch. `?numbers` behind the address shows how fast pictures come. Ctrl+C ends it. **There is no password: whoever reaches the address can play. So only over your own
Tailscale network, never on the open internet.** It was tried here without a graphics card, not yet on a Mac.

`data/town` and `data/finish` are made by that script and are not in the repository. An older `game/data/town` without its maker's mark stops the
script: delete that folder first.

| Where | What |
| --- | --- |
| `game/` | The Godot project. `main.gd` holds the town, the light and the hour, `place/` one script for each kind of thing |
| `game/data/` | The facts and choices: `place.json` (hour, latitude, air), `life.json` (who drives and walks), `driving.json` (the player's car and its goals), `surfaces.json`, `green.json`, `furniture.json`, `fronts.json`, `views.json` (the fixed views) |
| `game/addons/anka_world/`, `atum/` | The engine, its tools and its rules, pinned by `atum.lock.json` |
| `tools/` | From the map to the game. `all.sh` runs them in their order |
| `tools/try.sh`, `try.json` | From a clone to playing. Atum World does the work (`atum/tools/play/try.py`), `try.json` says what is different here |
| `research/measure/light.json` | Five photographs under a closed sky, by address, and where road, white wall and sky are on them. `python3 atum/tools/measuring/light.py research/measure/light.json PHOTOGRAPHS` reads them. None lies here |
| `research/measure/views.json` | The cameras of four photographs, for `--capture FOLDER shops-mall --views PATH`: the same picture from the game |
| `tests/` | Tests and `checks.json`, the list of them |
| [Vehicle tests](tests/vehicles.md) | Check a moving fleet, compare fixed camera views and record the VF 7 in traffic |
| `sources/` | What the place was built from: the map with its rules and corrections, heights, measurements, layouts of number plates |
| `CREDITS.md` | Every source with its licence |
| `STATE.md` | Where the work stands |

Take a newer engine with `git -C ENGINE fetch` and `python3 engine.py update ENGINE SHA`, then run the checks in
[AGENTS.md](AGENTS.md). Make a Mac app with `python3 atum/tools/play/package_mac.py game build/app --version 0.1.0`.
