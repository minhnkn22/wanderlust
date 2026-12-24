# The car park beside the pier · 24 December 2026

Between the road and the boulders beside the pier the native game had sand, with a kerb and a railing before it. The aerial photographs show a car park there with 86 stalls. Now it is there, with
its real slopes, kerbs and paint, and one can drive in, park, walk through it and drive out again.

![Before, left, and after](../records/runs/engines/lot/places.webp)

| Part | Where | |
| --- | --- | --- |
| Tools | Atum World's `tools/streets/lot.py` | Fits smooth ground to a laser survey, takes stains out of photographs of several years, cuts surfaces, kerbs, stalls and paint |
| Ground | Atum World's `streets/lot.gd` | Draws it, knows its height and where one walks and drives |
| Cars | Atum World's `streets/lot_cars.gd`, `vehicles/distant.gd` | Whole ones near the eye, light copies beyond, all of them solid |
| Lamps | Atum World's `props/street_lamp.gd` | From height and reach |
| Place | [`godot/regions/malibu_lot`](../godot/regions/malibu_lot) | `plan.json`, what was read off the pictures. `sheets.json`, `tone.png` and `lot.json`, what was made of it |
| Adapter | [`lot.gd`](../godot/malibu/lot.gd) | Colours, bins, bench, the neighbour's wall, lamps at night, and what stops a walker or a car |
| Gone | `godot/bake.js`, `makeRoom` | What the browser game draws there: sand, kerb, grass and old lamps. The browser game keeps them |

## Measured, read off, invented

- **Measured:** heights of the lane, the pavement and the car park, by the laser survey of 2023, within 2 cm of the surveyed points, half of them. Behind its pavement it lies up to 0.2 m over the edge of the road and falls to 0.16 m under it at the boulders. (Until the road got its [true width](godot-highway.md) it was measured from the crown of the road, and came out 0.45 m too low.) Kerbs of 12 to 15 cm.
  Height, reach and place of four lamps, the places of five bins and the wall of the neighbour.
- **Read off the photographs:** outlines, stalls and how they lean, arrows, red kerb, the blue bays, which way one drives. Patches and stains in the tar, from four photographs between 2018 and 2024. How
  light pavement, concrete and road are beside the tar.
- **By eye:** how dark the tar itself is, beside the game's own road. How bright the lamps are.
- **Invented:** which stalls are taken, by which cars. 27 of 86, where the photographs show 20, 21 and 37. The shape of the bins and the bench. The apron before the pier is flat, since the game's
  deck is.

## How it behaves

- A car comes in at the pier's end and goes out at the other, over dropped kerbs. The rest of the kerb, the edge above the boulders, posts and parked cars hold it.
- G, the self-driving, does not know the car park. It says so: drive out first.
- The ground under a walker or a car is the drawn one. Where it lies within a centimetre of the road it counts as the road, or feet stumble over the seam when somebody gets out at the pier.

## Not there

The attendant's kiosk, the steps down to the beach, paying, and other cars that come and go.

## Make it again

```sh
python3 godot/regions/malibu_lot/photos.py PHOTOS                                   # four aerial photographs, 1 MB
cd ~/anka-world && python3 -m tools.streets.lot tone PLAN TONE_PNG PHOTOS/*.tif     # plan.json and tone.png of the region, with whole paths
python3 godot/regions/malibu_lot/make.py PROJECT/data/route.json ~/anka-world       # `fit` behind it asks the survey again
node godot/check.mjs PROJECT --only car_park
```

A `MALIBU_CACHE` from before still holds the sand and the old kerb. The build refuses it, so bake again without one.
