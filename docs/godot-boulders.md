# The coast's boulders · 24 December 2026

The native game had one scan of a reef, 46 m long, squeezed to 30 m and thinned to 3,700 triangles, lying every sixty metres along the water. An aerial photograph
laid under the plan showed that Carbon Beach is clean sand. Real rocks lie in two places: a bank of boulders below the parking lot east of the pier, with single ones on the sand
beside it, and the point at the far end of Carbon Beach. 20 of the 23 reefs lay where there is no stone at all.

![Before, left, and after](../records/runs/engines/boulders/places.webp)

Now 675 stones lie in their real places at their measured size and direction, as five scanned boulders. A laser survey found 727 and an aerial photograph nine more. 61 of them
are left out, because they would rise less than 10 cm over the game's still water or not at all: 59 of them lie under it. [Evidence](../records/runs/engines/boulders/README.md).

| Part | Where | |
| --- | --- | --- |
| Tools | Atum World's `tools/measuring/lidar.py`, `stones.py`, `tools/scan_model.py` | Points of a public survey, the stones in them, and light packs from scans |
| Scans | [`godot/fixtures/boulders`](../godot/fixtures/boulders), Atum World's `assets/stones/boulders` | Poly Haven, CC0 |
| Place | [`godot/regions/malibu_boulders`](../godot/regions/malibu_boulders) | `plan.json`, the traced outlines. `stones.json`, what was measured |
| Adapter | [`boulders.gd`](../godot/malibu/boulders.gd) | Finds the drawn ground, tells the sea's height and the tones, hands the stones to the ground's shading |
| Gone | `godot/export.mjs` | The bake leaves the reefs out. The browser game keeps them |

## Measured, read off, invented

- **Measured:** place, length, breadth, height and direction of 727 stones, from the USGS survey of Los Angeles, about ten points on a square metre. Their mean tone against the dry sand
  beside them, 0.7, and its spread, from the aerial photograph.
- **Read off the photograph:** nine rocks in the water off the point, which the laser did not see. How far they stand out of it is a guess, and they go down to the game's bed.
- **Stand-in:** the scans are from South Africa. Their grain stays, their rust is toned down.
- **Not so:** the real bank falls 4 m from the lot to the sand. The game's whole coast lies 2.3 m above its sea, so the bank is lower here and its stones lie flatter. The lot behind it is
  sand here. The sand beside the pier lies at the waterline in the survey and 1.5 m below it
  in the game, whose bed is invented. So the water covers 41 of the 43 single stones there and 20 of the 29 at the point. They come back by themselves once the beach is measured too.

Both places can be seen from the road and the pier. Nobody can walk there, so the stones stop no one. `solids` has what is needed when that changes.

## Measure again

```sh
python3 ~/anka-world/tools/measuring/lidar.py https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23 points.npz \
  --box -118.6766 34.0368 -118.6738 34.0382 --box -118.6497 34.0370 -118.6470 34.0382
python3 ~/anka-world/tools/measuring/stones.py godot/regions/malibu_boulders/plan.json points.npz godot/regions/malibu_boulders/stones.json
node godot/check.mjs PROJECT --only boulders
```

A `MALIBU_CACHE` from before this day still holds the reefs. The build refuses it, so bake again without one.
