# The road goes on · checks

2 January 2027. What was changed stands in the [log](../../../DEVELOPMENT_LOG.md).

## The place where the road ended

The version before, `v-5902b766769a`, in Chrome on an M2 over the private link, 155 mph set and G: 28 minutes and 57 km, from the Incline past "1.8 mi Malibu", where the owner had stood before bare ground. The files were whole; the server had been down. The same thing came again by itself at km 53.5, at the end of `south_014`: two files of the next stretch hung for 20 s with the server up, and the car stood for about 25 s until they came. That version fetches one stretch ahead.

Frames: 98,089, half under 16.7 ms, 95 % under 16.8, 99 % under 33.3, 19 over 100 ms, the longest 1.28 s. Other programs used the same graphics chip.

## The game without a picture

Headless Godot 4.7.2 on Linux, 30 steps a second, `tests/checks.json`. An independent review of the branch found two faults that no test had: R was deaf for somebody who had not sat down yet, and the pictures of the road's surface were not among what is kept ahead, so a first crossing would still have failed. Both are mended, with a check for R in `quiet_drive` and the surfaces in `_surface_files()`. Each door is saved by itself now.

## The start

The engine's own picture and icon are gone from the start. The ground is dark blue and the icon is the compass of `src/assets/compass.svg`.

A save from before is read without a warning: `doors` keeps the first door under the name of its place, and the front door beside it. `saves` checks it.
