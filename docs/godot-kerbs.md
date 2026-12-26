# Malibu's kerbs

Beside the highway lay flat, sandy slabs with red bits that the browser game had made up. They are gone. There is a gutter now, a kerb of the height that California builds, and
a pavement of poured concrete. The kerb is red where it is red in Malibu, yellow before one row of shops, comes down before every way in, and has a mat of yellow bumps wherever
a crossing meets it, which is at nine ends of twelve. On the hill side the pavement begins 240 metres earlier, as the real one does.

![Before and after](../records/runs/engines/kerbs/before-after.webp)

## Where each thing comes from

| What | From | How good |
| --- | --- | --- |
| Red and yellow runs, and how much of the paint is left | NOAA's photograph of 28 January 2025, 7.4 cm a pixel ([`regions/malibu_kerbs/marks.json`](../godot/regions/malibu_kerbs/marks.json) marked by eye, `kerbs.json` measured) | ends to about 0.3 m. 61 runs, 557 m of them in this game's stretch |
| Lowered kerbs, 72 | the same, by eye | about half a metre |
| Height, slope and breadth of kerb and gutter, the ramp of a drive | Caltrans' Standard Plan A87A, type A2-6 | as drawn, but for the two things below |
| How light pavement and gutter are against the lanes | medians of 1.9 km of the same photograph: the pavement 1.8 times the lanes and a little warm, the gutter 1.1 times | |
| Lowered kerbs before the garages of the houses on the sea side | the garages, which are [this game's own](godot-beach-houses.md) | invented |
| Bumps at the crossings | Caltrans' A88A says that they are there. The photograph is too coarse for them | size inferred |

**Not as drawn:** the gutter lies 3 cm lower at the kerb than at the road and not 5, for the road and the cars parked on it are level right up to the kerb here. The pavement falls to its
back by one in eighty and does not rise, because the yards behind it lie lower than a real kerb. Both are in [`runs.json`](../godot/regions/malibu_kerbs/runs.json).

**Not found, so left out:** twelve faint runs, mostly in shade, that looked red to the eye and are not by the numbers. The tool names them.

**No kerb** before the café's forecourt, which is not there in reality, nor before the pier and its car park, which have kerbs of their own.

## What it made wrong

A photograph of the kerb says where one drives in. The [yards](godot-yards.md) had guessed, and the ways into nineteen of them were moved, by up to 15 metres. The inn's court had an entrance where there
is a wall of red paint. Two yards have a second way in now. Forty cars are gone that a photograph of 2010 had parked at what is a red kerb, a drive or one of this game's garages; 299 are left.
A trip saved in an entrance that is a wall now goes on with the car at the roadside near by.
Painted crossings and stop lines end at the gutter.

## What it does

- One steps up a kerb, or walks up the ramp. `road.gd` asks `kerbs.height`, and the old rule by the metre is only for a build without `kerb.json`.
- A car that goes over a kerb rises over two metres of way, as its wheels would one after the other. It used to sink into the pavement. Where a kerb ends it does so along the road too.
- Nobody drives onto the pavement anywhere but at an entrance, as before. The first shops' entrance lies before the kerb begins and keeps the ramp that the yard draws.

The kerb itself, its look and the tool that reads the photograph are Atum World's: `streets/kerb.gd` and `tools/streets/kerbs.py`, since its #84. Here are the marks, the runs, and [`godot/kerbs.mjs`](../godot/kerbs.mjs), which
puts photograph, yards, garages and crossings together. The tool wants more than one road with such a photograph before it could find the marks by itself.

## Check

```sh
node godot/check.mjs PROJECT --only kerbs        # every metre: height, ramps, ends, ways in, crossings, parked cars, feet against what is drawn, and wheels
node godot/check.mjs PROJECT --only older_trips  # trips saved in entrances that have moved
cd godot/regions/malibu_kerbs && python3 make.py WORK ATUM_WORLD --look    # measures the paint again
```

[Pictures and costs](../records/runs/engines/kerbs/README.md).

## Known gaps

- It is the street three weeks after a fire, and what lorries, trees or the shade of houses hid is missing.
- The browser's drain covers are gone with its slabs. The real drains are not read yet.
- The pavement is equally broad everywhere. The real one narrows, ends and begins again, and past the forecourt it is a strip of earth here.
- The browser game keeps its own kerbs.
