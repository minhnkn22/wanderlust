# The trees of the highway

The laser survey that gave Malibu [its houses](godot-hillside.md) saw its trees as well. The native game has them now where they stand and as high as
they are: palms by the villas, street trees, hedges between gardens, the blue gums along the ridge. The browser game had dealt out its own by lot: the
same cloud of leaves everywhere, and a palm every sixty metres along the kerb, where there is none.

## What is real and what is not

| | Where it comes from |
| --- | --- |
| Where a tree stands, how high it is, how broad | the points of the USGS survey of 2023, each measured from the ground right below it, a metre a cell |
| Which ones are palms or narrow cypresses | their shape in the same points: one sees past the stem on three sides of four |
| How green each is, and how bright | the aerial photograph of 2022 (NAIP). The lanes of the highway in the same photograph say how bright it is, and its deepest shadows how much of it is air |
| Which kinds there are | what people have recorded in Malibu on iNaturalist, planted ones included, and photographs of the place |
| What a kind looks like | proportions off photographs, leaves and bark from CC0 scans, see [the credits](../godot/regions/malibu_trees/plants/CREDITS.md) |
| **Which kind a tree is, unless it is a palm** | **a guess**: tall ones are blue gums, and lots are drawn for the rest. No survey tells an oak from a ficus |
| How old it is | what was felled or planted since 2023 is not known here. The fire of January 2025 burned much of this coast, and the game shows it as it was before |

A narrow tree lower than 8 m and less than 2 m broad is missed. What is lower than 3.2 m stays the browser's: bushes, agaves, scrub.

## How it is made

```sh
python3 godot/regions/malibu_trees/make.py WORK ATUM_WORLD PROJECT/data
```

goes from the surveys to `trees.bin` and `ground.bin` in that folder: three minutes for the laser points, one more for the rest.
`PROJECT/data` is that of a native build, for its hills. `survey.json` says what is asked for and which kind stands for what. The plants are grown from
`species.json` by Atum World's `tools/planting/grow.py`.

`node godot/trees.mjs DATA`, a step of `godot/build.mjs`, puts them in the place of the browser's:

- out go its trees, all cards of leaves 2.6 m high and more, and every palm beside the road, trunk and crown
- of the surveyed ones it leaves out those in a wall or a house, some thousand at the back of the hill where no ground is drawn, and those where the game has a place of its own: the café's forecourt,
  the player's house and the way to it from the car, the pier and its car park
- each trunk within 90 m of the road becomes a box that stops a car or a walker. One pushes past a shrub

`godot/malibu/trees.gd` hands them to Atum World's `planting/thicket.gd`: leaf by leaf to 26 m, a tenth of that to 100 m, then as pictures, to 900 m. They
throw shade, move in the wind and darken the ground below. `--no-trees` hides them, and their trunks stay solid, `--economy` draws fewer of them near.

`godot/tests/trees.gd` holds that all of them open, none stands on the road or the pavement, no trunk is air and a trip saved in one goes on beside it.
`godot/tests/roadside.mjs` holds that none stands in a house or on nothing, and that no older one is left where they are.

## Cost

Whole frames are at most 1.1 ms longer than in the game before, of 18 to 24 ms, in six views on an M2 Mac mini at 1280 × 720: where the browser's cards of leaves went, others came. Textures hold
95 MB more. [Numbers and pictures](../records/runs/engines/trees/README.md).

## Known gaps

- Kinds are guesses, as said. Red flowers of bougainvillea come out as a reddish bush.
- The boxes of trunks are as thick as a rule says, and the drawn trunks a little thinner or thicker.
- Bushes below 3.2 m are not the real ones yet. [Hedges and front walls](godot-hedges.md) by the beach are.
- No dead or burned trees, and no fruit, blossoms or litter.

## A hill that flashed

Now and then a far bush on the hills lit up green for one moment. That was older than these trees and came to light while looking at them. Where a card of leaves covers a sliver of a pixel, the graphics chip carries on what its corners hold far beyond them, and bloom made a
disc of the one pixel that came out a hundred times too bright. From six places on the pavement the former game did it 5 times in 360 moments, this one not once in 660. `scenery.gd` limits what the corners bring, and Atum World's leaves do too.
`godot/tests/flashes_views.gd` watches four of those places and needs a screen (`node godot/check.mjs PROJECT --metal`).

## What is shared

Everything that measures, grows and draws them is Atum World's: `tools/measuring/canopy.py`, `tools/landscape/growth.py`, `tools/planting` and `planting/`. Here stay the
kinds of this coast, the rules in `survey.json`, and `trees.mjs`, which takes trees out of the browser game's bake. A second warm coast would be the reason to move the eight kinds to `assets/`.
