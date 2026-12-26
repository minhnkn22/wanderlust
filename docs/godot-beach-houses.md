# The houses along the beach

Between the highway and the sand stands a row of 120 houses, along nearly all of
the 2.9 km that one drives. Until now they were blocks of the browser game: the right
place, an invented height, one of a few fronts. The native game now has the
bodies of the real ones.

## What is real and what is not

| | Where it comes from |
| --- | --- |
| Where a house stands, its outline | Los Angeles County's building outlines |
| Heights, roofs, the low part before a high one, houses newer than the map, houses that are gone | the USGS laser survey of 2023, public domain |
| Walls and [hedges](godot-hedges.md) before and between the houses | the same survey, and an infrared photograph |
| The colour of 101 roofs | NOAA's aerial photograph of 2010, the one of the [road](godot-highway.md) |
| **What is a garage, how many storeys a height holds, windows, doors, balconies, finishes and the colours of walls** | **invented**, in the manner of the place. No house looks like the one at its address, and none is meant to |

Half of the roofs fit what the laser saw to within 0.68 m, counted when they were
fitted, before palms were cut off them and 31 houses moved back. The county's
layer also holds addresses and tax data. The first download, on 24 December,
took them along to this computer. They were never used or put into Git, and the
file is deleted. What is in `outlines.json`, and what `make.py` asks for now, is
the ring and the county's row number. The newer outlines of 2023 are for members
only and were not used.

Three stretches are kept open by hand, in `survey.json`: our home with its
dunes, the way to the second beach, and the pier.

## How it is made

`python3 godot/regions/malibu_fronts/make.py WORK ATUM_WORLD` goes from the
surveys to every file in that folder and gives the same bytes each time. It uses
Atum World's `tools/houses`. `style.json` is written by hand and says which
finishes and openings there are; `survey.json` says what the place wants
otherwise. `WORK/sheets` shows each house as the laser saw it beside what was
made of it, the worst first. Look there before anything else.

`node godot/fronts.mjs DATA`, a step of `godot/build.mjs`, takes the browser's
houses, their gardens and what stood inside the new ones out of the baked
sections (18,727 pieces; the game's data got 18 MB smaller), gives `route.json`
the walls to bump into, and plants the hedges.

`beach_houses.gd` shows them with Atum World's `fronts/`: windows, balconies and
rooms as geometry within 90 m, drawn into one quad for each strip beyond.
`--economy` halves that. Lamps hang over 168 doors. `--no-fronts` leaves the
row out of the picture only, for comparing: its walls and hedges stay.

## What the game does with it

- Houses are as solid as they look. One walks between and behind them along the
  three stretches of open beach: at home, at the second beach and past the
  pier. Elsewhere the way ends at the pavement's edge, as before, also
  where a gap lets one see the water.
- A trip saved on sand where a house stands now goes on beside it, or beside the car.
- The pavement is free from end to end. Where a house reaches over it, it was
  moved back: 31 of them, 1.5 m at most, `moved` in `houses.json`.

`godot/tests/beach_houses.gd` holds all of this.

## Known gaps

- Fronts of houses that people know by sight are not theirs. They need photographs that may be used.
- Trees by the houses are missing. The survey has them, and they are the next use of the same points.
- One cannot go into any of them.
- Houses across the road, on the hill side, have [a page of their own](godot-hillside.md).

## What is shared

`tools/houses`, `fronts/`, `assets/walls/coast` and the lamps are Atum World's.
Here stay the outlines, the rules in `survey.json` and `style.json`, and
`fronts.mjs`, which takes houses out of the browser game's bake. Nobody else has
such a bake; a second game with one would be the reason to move it.
