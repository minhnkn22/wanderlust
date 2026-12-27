# Lights, lamps and people who cross

> **Since 27 December 2026 the highway has no lights and no crossings.** The owner saw five red lights in three kilometres and wants the drive to flow. The lights are real: they were measured from a
> photograph, because Pacific Coast Highway is a town street in Malibu. North of there the road has none for long stretches. `open` in `godot/regions/malibu_highway/lights.json` takes out masts,
> stripes, stop lines, the words before them and the people who cross. The 92 lamps stay. Without that line all below is back, and its test is `godot/tests/lights.gd` at commit 8a04a39f.
>
> Traffic goes 52 to 64 mph now and the car drives 70 by itself (- and =, up to 155). By hand it does what the real one does, 155 mph. It used to hold itself at 34 mph when food, water or comfort had
> run out. That is gone. City streets keep their lights, by Atum World's `streets/signals.gd`, pinned at #92.

Pacific Coast Highway in Malibu has traffic lights over it, street lamps along
it and people who press a button to get across. The native game had three
painted crossings that nobody used, toy lamps from the browser game and a
hanging light at the pier that did nothing. Now the real masts stand there.

## What is there

| | How many | Where it comes from |
| --- | --- | --- |
| Crossings with lights | 5: Carbon Beach, 16164, 16983, 17471 and the pier | stop lines, stripes and masts in NOAA's photograph of 28 January 2025 |
| Crossing with a warning only | 1, at 16605 | the same. Amber lamps and a sign on two arms, no stop line heads |
| Masts | 12 measured, 4 posts added by us | the 12 from the photograph. The posts carry a button where a crossing had none on that side, for somebody has to be able to press it |
| Street lamps | 92, five of them beyond the photograph's end | the same photograph. The last five go on at the spacing before them |
| Speed | 45 mph | painted on the road, and in OpenStreetMap |

`godot/regions/malibu_highway/lights.json` holds the places, and
`godot/signals.mjs` makes `data/lights.json` and the posts one runs into from
it, as a step of `godot/highway.mjs`. It takes the browser's lamps, their
pools of light and its light at the pier out of the baked road, and stops if
it finds another number of them than before.

**Heights** follow from shadows. The photograph has a day, a shadow's direction
tells the hour and so how high the sun stood
([shadow.py](https://github.com/anka-ventures-labs/atum-world/tree/main/tools/measuring)).
Seven shadows agreed on the hour within 41 minutes. Then Caltrans' Standard
Plans say which mast has that height and reach, and their sizes are drawn.

**Times** follow the American manual: amber as long as a driver at 45 mph
needs, seven seconds to set out, then a count down for whoever walks 1.07 m
a second. The road has green until somebody presses.

## How it plays

- **Traffic** goes 43 to 55 mph instead of 40 to 63, and stops at red with a braking that a
  person would use, softer in the wet.
- **The car that drives itself** does the same. It drives 45 now. The keys - and = change that as
  before. Trips saved with the old 85 come back with 45; any other
  choice is kept. Asked for more than 80, it comes to a light at 80 all the
  same, for from more nobody could heed an amber made for 45. Who drives by
  hand at 125 and hands over right before a light can still be carried over it.
- **On foot**, E at a mast presses the button. The walk sign and its count down
  follow.
- **People** come along the pavement, press, wait, look and cross, by day one
  party in a minute or so and few by night. They are six of Atum World's visitors, with recorded
  steps, so their feet stay where they are set down. They do not step before a
  car that cannot stop any more, and no car drives into them, the player's
  neither. Stand in their way and they go round you. Park across it and they
  turn back. Cars wait at red until the last one is off the road.
- **By night** the eight nearest lamps are real lights, the others a pool on the
  road and a point of light.

## Whose is what

| Atum World | Malibu |
| --- | --- |
| masts, heads, lenses, sizes, clock, `streets/signals.gd`, `signal_clock.gd` | where they stand, `lights.json` |
| lamps by the hundred, `roadside/lamps.gd` (made for Hanoi, used unchanged) | their places and tone |
| steps and people who cross, `people/walking.gd`, `crossers.gd` | who, how often and along which pavement: `signals.gd` |
| heights from shadows, `tools/measuring/shadow.py` | the photograph's strips, not in Git |

What stays here, `lights.gd`, ties the clocks to this game's own traffic and
driver. Atum World's `streets/ride.gd` has its own traffic, which knows lights
already. A third game with traffic of its own would be the reason to move it.

## Guesses and gaps

- The symbol on the sign at 16605 cannot be read from above. A walker is the
  usual one. That its lamps blink only after somebody has pressed is a guess too.
- Which lamps are lit how brightly and in what tone: warm white LED, by eye.
- Side streets never ask for green, and there are no phases for turning left.
- No street names on the arms yet, though the real ones have them.
- Caltrans has set 35 mph for its works until about the end of 2026. The
  game keeps what is painted.
- After the fire some lights may have been worked on. What stands here
  is how it was on that day in January 2025.

## Checks

`godot/tests/lights.gd`: masts stand behind the kerb with their arms over the road, both
buttons of each crossing can be reached, cars stop before the line and go on, nobody is over it at red from any distance, dry or wet, at 45 or 85, the assisted car does not take waiting for being stuck, a button is reached and pressed on
foot, an old trip loads, people cross at "walk" only, past masts, a parked car, a car that sets off from beyond the line or is pushed from behind, and a player who stands there. `post_contact` runs into
every post, `traffic` passes and turns at 45 and at 85 mph, `yards` walks past
the masts. [Pictures and costs](../records/runs/engines/signals/README.md).
