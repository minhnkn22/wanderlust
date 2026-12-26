# The yards before the shops · 26 December 2026

The shops on the hill side of Malibu's highway stood in bushes, some of them behind a fence. The aerial photograph has car parks, forecourts and driveways there. Now the native game has them: 31 yards along
2.7 km with 33 entrances, 142 stalls and 62 parked cars. One turns in from the road, parks before a shop and drives out again, or walks over the pavement to its window.

![Before, left, and after](../records/runs/engines/yards/before-after.webp)

| Part | Where | |
| --- | --- | --- |
| Layout | Atum World's `tools/streets/yards.py` | Fits yards drawn as a few corners to houses, hill and trees, lays entrances and low walls, keeps the stalls that have room |
| Cutting, ground, cars | Atum World's `tools/streets/lot.py`, `streets/lot.gd`, `streets/lot_cars.gd` | As for the [car park beside the pier](godot-car-park.md) |
| Place | [`godot/regions/malibu_yards`](../godot/regions/malibu_yards) | `yards.json`, what was read off the photograph, `make.py`, and `lot.json`, what was made of it |
| Adapter | [`yards.gd`](../godot/malibu/yards.gd), on top of [`lot.gd`](../godot/malibu/lot.gd) | Colours, how full they are, what stops a walker or a car on this side of the road |
| Gone | [`fronts.mjs`](../godot/fronts.mjs), [`trees.mjs`](../godot/trees.mjs) | Fences, bushes and boxes of the browser game that would stand in a yard, and shrubs. Its poles stay, for they carry wires, and those between pavement and yard are solid now |

`road.gd` keeps a list of such grounds, `lots`. A third needs a file in `data/` and a line there.

## Measured, read off, invented

- **Read off the photograph of 12 May 2022** (NAIP, 0.6 m, laid out straight along the road): outlines, what they are paved with, rows of stalls and how far apart, by eye, good to about a metre.
- **Measured in it:** how light each finish is against the lanes of the road, in the sun and without cars: tar 1.1 times, pavers 1.4, concrete 1.7, gravel 1.8. The yards of one finish differ by up to twice, and so they do here (`tone`). The lanes themselves are as light as [the photograph of 2025](godot-road-surface.md) makes them.
- **Told by the cars at the kerb:** a dropped kerb cannot be seen from above. An entrance lies where none of the [surveyed cars](godot-highway.md) stands. A third of the first guesses would have been parked over. Eleven then moved aside again for lamps and poles, which stand where the browser game put them.
- **Not as it is:** all yards are flat and as high as the pavement. The game's hill begins 26 to 34 m from the middle of the road, some real yards go on to 45 m. Where the hill cuts one off stands a wall of half a metre, and rows that lay behind it have moved forward or are left out.
- **Invented:** which stalls are taken, by which cars.

## How it behaves

- A car comes in only over an entrance. Elsewhere the back of the pavement holds it, as before.
- G, the self-driving, asks to be driven out first, as in the car park.
- The shop and café with its forecourt, where the game's first errand leads, stays as it was.
- Trips saved before stand on the road or the pavement and are not touched. Who was saved where a lamp is solid now walks out of it.
- Street lamps and poles are solid only where a yard begins behind them. Elsewhere one still walks through the 15 cm of a lamp at the back of the pavement.

## Cost

None that can be told from the noise: six views by day differ by -1.6 to +0.4 ms of 19 to 24. [Numbers](../records/runs/engines/yards/README.md).

## Not there

Yards behind the houses, parking for the inns' upper floors, wheel stops, bins, signs, oil stains, a lowered kerb: the entrance comes down to the road before a kerb that runs through. Nobody comes or goes in a car.

## Make it again

```sh
python3 godot/regions/malibu_yards/make.py WORK ATUM_WORLD      # WORK/ground.npz: the hills of a build, by ../malibu_hillside/make.py
GODOT=... node godot/check.mjs PROJECT --only yards
```

## What is shared

All of the layout, the drawing and the cars. `make.py` only knows where Malibu keeps its houses and trees. The rules for walkers at the back of a pavement stay in `yards.gd`: a second game whose
road is closed beyond its pavement would be the reason to move them.
