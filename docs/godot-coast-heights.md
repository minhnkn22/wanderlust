# The coast's real heights · 24 December 2026

The plan of Malibu's coast was surveyed and its heights were drawn by hand. The road stood 2.3 m above the sea. It is 4.3 to 7.8 m. The sand ran out to a flat bed 1.5 m under the
water, which nobody had measured. So the pier lay on the water like a raft, the bank beside it was a doorstep, and 61 of the boulders that were measured there had drowned.

![Before, left, and after](../records/runs/engines/heights/views.webp)

Now the beach, its waterline and the seabed come from a survey. The road stays where it is and the sea lies 5.2 m under it, which is the mean of the real road over the 2.9 km that one can drive.
[Evidence](../records/runs/engines/heights/README.md).

| Part | Where | |
| --- | --- | --- |
| Tool | Atum World's `tools/measuring/ground.py` | Land and seabed out of a published height model, onto a place's grid |
| Place | [`godot/regions/malibu_coast`](../godot/regions/malibu_coast) | `plan.json`: which model, which grid. `make.py`: how the real heights fit a flat road. `coast.bin` and `coast.json`: the result, 0.3 MB |
| Join | [`godot/coast.mjs`](../godot/coast.mjs) | Gives them to the bake, the water and the ground |
| Sea | [`sea.gd`](../godot/malibu/sea.gd) | The one height of still water. The build refuses another one than `coast.json` has |

## Measured, scaled, left alone

- **Measured:** the waterline, the seabed to 3.7 m down and the shape of the beach. USGS CoNED, a model of land and seabed at 1 m from surveys between 1930 and 2014, public domain. The sea's
  own height, 0.8 m in that model, is mean sea level at the tide gauge in Santa Monica.
- **Scaled:** the game's road is flat and the real one is not. Land between the sea and the road is stretched or pressed by up to a third to meet it. Everything under water keeps its depth.
- **Cut off:** below 3.7 m the bed goes on flat. The pier's piles end there and the water hides it.
- **Not so:** sand moves. This is one state of the beach, and winter takes much of it away. Within 32 m of the road's middle the ground is still the game's own. The lot behind the bank
  beside the pier is sand here.
- **Left alone:** the browser game keeps its drawn coast. Both run the same source, and `coast.mjs` changes `src/tide.js` and `src/coast.js` only on their way into the native bake.

## What had to follow

- **Umbrellas** floated 1 to 3 m over the new sand. The browser game puts them down when somebody comes near, and nobody walks in the bake. They hung at road level before too, unnoticed.
  The bake visits each one now. The ones round the lifeguard stands ask for the ground themselves, in both games.
- **Waves** were drawn for a steeper bed. Their troughs laid the real one bare in patches. Beyond the wash a
  trough now takes less than half of the depth, for the water and for the wet sand under it.
- **Boulders:** 734 of 736 lie in the open, 675 before.

## Measure again

```sh
python3 ~/anka-world/tools/measuring/ground.py godot/regions/malibu_coast/plan.json real.npz
python3 godot/regions/malibu_coast/make.py real.npz PROJECT/data/route.json
node godot/check.mjs PROJECT --only boulders
"$GODOT" --path PROJECT --script "$PWD/godot/tests/heights_views.gd" -- --capture-trial DIR
```

Reading takes half a minute and wants numpy, scipy and rasterio. A `MALIBU_CACHE` from before this day holds the old beach. The build refuses it, so bake again. It also refuses scenery
and walkers' heights that come from two different coasts.
