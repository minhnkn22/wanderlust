# The road goes on · checks

2 January 2027. What was changed stands in the [log](../../../DEVELOPMENT_LOG.md).

## The place where the road ended

The version before, `v-5902b766769a`, in Chrome on an M2 over the private link, 155 mph set and G: 28 minutes and 57 km, from the Incline past "1.8 mi Malibu", where the owner had stood before bare ground. The files were whole; the server had been down. The same thing came again by itself at km 53.5, at the end of `south_014`: two files of the next stretch hung for 20 s with the server up, and the car stood for about 25 s until they came. That version fetches one stretch ahead.

Frames: 98,089, half under 16.7 ms, 95 % under 16.8, 99 % under 33.3, 19 over 100 ms, the longest 1.28 s. Other programs used the same graphics chip.

## The game without a picture

Headless Godot 4.7.2 on Linux, 30 steps a second, `tests/checks.json`. An independent review of the branch found two faults that no test had: R was deaf for somebody who had not sat down yet, and the pictures of the road's surface were not among what is kept ahead, so a first crossing would still have failed. Both are mended, with a check for R in `quiet_drive` and the surfaces in `_surface_files()`. Each door is saved by itself now.

## Without a line

Build `v-330c115f1368` in Chrome on an M2, 155 mph set and G, the page's server stopped while it drove.

- Stopped 108 s in, on `south_000`: the car drove 9.9 km and over three joins in the next 330 s, without a wait and without a word about it. All of that had been kept ahead.
- Stopped before anything was kept, at the end of `south_015`: the car stood at the edge with "Connection lost. Sit tight, you'll drive on as soon as it's back." With the server up again the next stretch opened 18 s later and the car drove on by itself; 400 m took 37 s in all. The run also showed a fault: every two seconds the autopilot set off again, a few metres on, and the message blinked. It waits now, with a check in `quiet_drive`.

## The start

The engine's own picture and icon are gone from the start. The ground is dark blue and the icon is the compass of `src/assets/compass.svg`.

A save from before is read without a warning: `doors` keeps the first door under the name of its place, and the front door beside it. `saves` checks it.

## From Santa Monica to Big Sur

`v-330c115f1368`, moved along the lane by the page's test command at 150 m/s set, about 100 m/s in the end, twice as fast as the game's fastest car: `south_000` to `south_119`, 422 km, without a stretch missing. It came to a stand twice, and neither time because of the road.

- **The end of the south.** The car went past the circle of 30 m in which a scene hands over to the next, and stood on the last of the road. The test moves a car that has no speed, and the autopilot crossed there 400 m later. But one long picture at 155 mph is enough to jump over the circle, and so is a next place that does not come the first time. `crossing()` now takes whoever is past it and still looks out, and `through` checks it at every join (401 checks).
- **A jump over 40 km of Big Sur.** G, pressed while the next stretch was still coming, used the old way to the next stop. The autopilot does not do that any more where a road leads on: it waits and says so. Two checks in `quiet_drive`.

## From Big Sur to the hotel

`v-009a25a50c45`, with both mended, in the same Chrome, 1440 by 810. The saved trip of the version before opened in it where it had stood.

- **Gorda to the north of Big Sur by G**, 155 mph set, as a player has it: each of the detailed stretches, 65 km, without one wait for the road. The autopilot took a break at Ventana and, at Bixby, parked, got out, took the picture and drove over the join to the north without a stop. Half and 95 % of 240 frames at Little Sur took 16.7 ms.
- **Garrapata to Fort Point**, moved along at 130 m/s set: `north_000` to `north_061`, 216 km, sunset at Santa Cruz and dark at Pacifica, without a stand. From Fort Point G drove through the city to Bush Street.

With the first part that is the whole coast, each stretch drawn in a browser. South and north were moved along by the test command, which drives on the lane but has no traffic to mind; Big Sur and the city were driven.

On a MacBook that other programs held at 12 frames a second the detailed stretches came late, since files are taken in once a picture. At 60 they are there long before.

Known: from 80 km before Fort Point the page asks for that place's settings before they are there and logs "Parse JSON failed" once a stretch. Nothing is missing because of it.

## The morning in the page

Build `v-955c1859e6ba`, looked at in the same Chrome: the film runs while the game loads, the chooser shows the two travelers in the clothes that were asked for, the front door opens, the clock stands on the map, and G goes from the bedroom through the café to the car. Three things came out of it. The greeting was longer than the room between the map and the guide and lost its end; it is two short sentences now. Somebody without a name was a "traveller", and is a "traveler" now. The film still showed the café's first sign; its shot was taken again and laid over the old one with `tools/film.py --only point`.

`story` had asked for the old greeting and asks for the new one.

Known: on the way through the café's door the camera goes through the beam over it for a moment.
