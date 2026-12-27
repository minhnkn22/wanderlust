# Malibu's hedges and front walls

Between the highway and the beach houses stood solid green boards. 98 of the 158 pieces were meant as hedges, and many of those were the rim of a tree. Now 395 metres of hedges in 68 pieces and
179 metres of walls stand where they were measured, with the height and breadth that they have.

![Before and after](../records/runs/engines/hedges/before-after.webp)

## Where each thing comes from

| What | From | How good |
| --- | --- | --- |
| Where a hedge or wall runs, how high and how broad | the laser survey of 2023 (USGS, CA_LosAngeles_1_B23), each half metre | a few decimetres. Checked by laying all of them over NOAA's photograph of January 2025 |
| What is a hedge and what a wall | the infrared photograph that [the trees](godot-trees.md) are read from (NAIP) | good on the whole. One thinner than about a metre and a half is taken for a wall |
| Tone of each hedge | the same photograph | measured, drawn softened |
| Leaves | two of ambientCG's sets, CC0 | the kinds are a guess: fig where a hedge is higher than two metres, else pittosporum |

A hedge that hides a wall is drawn and the wall is not. Tops of hedges are no longer counted as trees, so 27 trees went.

## In the game

- `godot/regions/malibu_fronts/houses.json` has `edges`, the walls, and `hedges`. [`fronts.mjs`](../godot/fronts.mjs) makes boxes of both to bump into. A hedge gives way for 12 centimetres.
- [`trees.gd`](../godot/malibu/trees.gd) plants them with Atum World's `planting/hedges.gd`. Their two plants are in `godot/regions/malibu_hedges`, made by `tools/planting/grow.py`.
- No house has a garage behind a hedge or wall that was seen up to nine metres before it.
- A trip saved where a hedge stands now goes on beside it. `godot/tests/beach_houses.gd` loads one in the middle of each, and asks that hedges are solid, off the pavement and the car park, and leave three metres of every way in.

To make them again, run `godot/regions/malibu_fronts/make.py`, then `malibu_trees/make.py`, as [the houses' notes](godot-beach-houses.md) say.

## Known gaps

- What they cost in a frame has not been measured. A game was being played on the only machine for it.
- The faces of long high hedges look even. Real ones have holes and brown spots.
- Tops are bright against the sun, as the trees' are.
- A strip of bare earth lies between some pavements and hedges.
- The hill side has no measured hedges yet. `massing.py` needs `edges` in the hill side's survey for that.
