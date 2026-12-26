# The highway at its true width

Pacific Coast Highway through Malibu has two lanes each way, a lane between
them to turn left from, and room to park at either kerb: 25 metres from kerb
to kerb. The browser game drew it half as wide, with a guard rail along the
sea. The native game now has the real one.

Its [lights, lamps and crossings](godot-signals.md) have a page of their own.

## Where it comes from

Everything was read off NOAA's aerial photograph of 2010 (the same as for the
[car park](godot-car-park.md) and the beach; see [DATA.md](../DATA.md)), with
`tools/measuring/kerbside.py` of Atum World:

| File in `godot/regions/malibu_highway/` | What it holds | How it was got |
| --- | --- | --- |
| `road.json` | kerbs, lines and lanes, metres from the middle | measured from the painted lines, half a pixel is about 0.08 m |
| `markings.json` | every line, turning bay, stop line, crossing, arrow and word | traced on the straightened photograph, again in December on [a finer one of 2025](godot-road-surface.md) |
| `plan.json` | where to look for parked cars, what was corrected by eye | the finder's list, checked car by car |
| `parked.json` | 361 parked cars: place, length, colour. 339 are in the game, for two would stand on crossings | found by the tool, corrected with `plan.json` |
| `models.json` | which of our six car models stands for which length | our choice |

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
  and simple beyond 60 m.
- The pier's old crossing, slabs in the browser game, is taken out. The real one
  is painted with the other lines.

Cars that are longer than what stood there move up a little, so that nobody touches.

## What the game does with it

The game drives in the right-hand lane (7.3 m from the middle), overtakes in
the left one (3.5 m) and stops at the kerb (11.2 m).

- One stops on the side one comes on, at the dunes and at Surfrider Beach, and
  crosses the road on foot. For the pier and the café the car crosses by itself.
- Other cars wait for somebody who stands in either of their two lanes, not only
  in their own.
- Trips saved on the narrow road move over when they are read (`older.gd`): the
  forecourt with everybody on it as one, lanes to lanes, the pavement as it was
  moved. A trip says how wide its road was. If somebody is parked at the car or
  its door now, it goes to the nearest free place at a kerb. R does the same for
  whoever cannot get into their car.
- Other cars that wait for a walker stay, however far off the walker's own car is.

Three faults came to light because tests failed for another reason than an old
number, and all three are mended: the charger no longer knew the car beside it,
a car that drove by itself thought it was stuck while its driver was still
getting in, and near the end of the road, at Surfrider Beach, it had no room to
come to its stop again and tried for ever.

## What it costs

On an M2 in 1280 x 720 the parked cars take 1.5 to 3.5 ms a frame, the more the
closer one is to them, and under 0.1 ms for the processor. Three things kept it there: only the
cars within 14 m on foot, or 9 m at the wheel, are whole ones, these leave their
shadow to the light copy, and one of each model stays loaded.

## Check

```sh
node godot/check.mjs PROJECT --only highway
node godot/check.mjs PROJECT --only older_trips
```

Every metre of all four lanes is free, no two cars touch, each is solid and looks
the right way, one gets across the road on foot, and a car that waits for a walker stays.
`older_trips` reads fifteen trips that the game of 24 December saved on the narrow
road, `godot/fixtures/older_trips`, and 1,061 more made from one of them: a car on
either side every twelve metres, and a walker wherever a car is parked now. Everybody stands free, can use what they were
using, gets in and drives off.

## Still wrong

- Red kerbs are the browser game's invention. Where the photograph has a car they
  are plain now, the others stayed red without a source.
- The driveways and the garage fronts on the sea side.
- The road narrows past Surfrider Beach in reality. Here it does not.
- The houses stand where they stood, so the strip before some of them is narrow.
- The road is flat across. The real one falls some 0.2 m from its middle to the
  kerb.
