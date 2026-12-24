# The highway at its true width

Pacific Coast Highway through Malibu has two lanes each way, a lane between
them to turn left from, and room to park at either kerb: 25 metres from kerb
to kerb. The browser game drew it half as wide, with a guard rail along the
sea. The native game now has the real one.

## Where it comes from

Everything was read off NOAA's aerial photograph of 2010 (the same as for the
[car park](godot-car-park.md) and the beach; see [DATA.md](../DATA.md)), with
`tools/measuring/kerbside.py` of Atum World:

| File in `godot/regions/malibu_highway/` | What it holds | How it was got |
| --- | --- | --- |
| `road.json` | kerbs, lines and lanes, metres from the middle | measured from the painted lines, half a pixel is about 0.08 m |
| `markings.json` | every line, turning bay, stop line, crossing and arrow | traced on the straightened photograph |
| `plan.json` | where to look for parked cars, what was corrected by eye | the finder's list, checked car by car |
| `parked.json` | 360 parked cars: place, length, colour | found by the tool, corrected with `plan.json` |
| `models.json` | which of our six car models stands for which length | our choice |

Words painted on the road are left out: they cannot be read in the photograph.
The kinds of car are ours; the photograph only tells length and colour. Four
places have no parked cars although the photograph shows some, because one
stops there in the game: `own` in `road.json` lists them.

## How it is built

`node godot/highway.mjs DATA` works on the baked road sections, as a step of
`godot/build.mjs`:

- The road is widened to its kerbs and painted anew.
- What stood beside the road moves out by 6.2 m: pavements, lamps, masts,
  signs and the forecourt with the café. Houses and the pier stay where they
  are. The strip between the pavement and 17.5 m gets narrower.
- The guard rail, bushes that a house or the forecourt now covers, and plants
  where cars drive and people walk are taken away.
- The hill behind the forecourt is cut back by the same amount.
- `highway.json` gets the parked cars. The game places them with Atum World's
  `lot_cars.gd`, the same as in the car park: solid, lit, with number plates,
  and simple beyond 90 m.

The game drives in the right-hand lane (7.3 m from the middle), overtakes in
the left one (3.5 m) and stops at the kerb (11.2 m).
