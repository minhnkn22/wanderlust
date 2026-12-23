# First playtest of the coast · evidence

23 December 2026, M2 mini, Godot 4.7.2, Atum World ba75c89. Left is the game after #56, right is this work, at the same hours.

![Pier at 15:30, open sea at 18:03, pier at 14:00](outside.webp)

![Driver's seat at 14:00 and 17:00](cabin.webp)

The first pair faces different ways because the new bench faces the sea on its own side.

## Checks

All repeated after the review fixes. Clean build, native suite in three parts, 116 npm checks (9 browser checks left to CI), 15 standard views in full quality and Economy, Mac display guard, Atum World's suite. A photo was saved through the 7 key and opened.

## Frame time

Milliseconds at 1920x1200 with 3D at 67 %, no vertical sync, means. The Mac was shared and a browser was using its graphics chip at times, so treat 2 ms as noise.

| View | Before | Now | Economy before | Economy now |
| --- | --- | --- | --- | --- |
| Driver's seat | 34.8 to 35.5 | 36.2 to 39.6 | 24.9 | 27.6 |
| Road at 18:00 | 18.5 to 20.3 | 19.4 to 19.7 | 13.5 | 14.1 |
| Café | 20.6 to 22.0 | 20.7 to 21.3 | 12.7 | 13.8 |
| Night | 27.3 to 28.9 | 29.7 to 30.0 | 21.5 | 23.6 |
| Pier, same pose toward the sea | 17.9 to 18.0 | 22.3 to 23.9 | 14.4 to 15.0 | 16.0 to 16.3 |
| Pier, same pose toward the shore | 22.3 to 29.6 | 24.2 to 25.4 | 17.5 to 18.4 | 18.5 to 18.7 |

Looking out to sea costs about 5 ms more in full quality and 1.5 ms in Economy. Taking parts out one at a time found no single cause: benches, boats, sea and sky each account for about a millisecond. The driver's seat remains the slowest view and is not at 60 frames a second on this machine.

## Café camera

| Turn, rad/s | Frames behind a wall, before | Now | Largest step now, m |
| --- | --- | --- | --- |
| 1.0 | 27 | 0 | 0.25 |
| 1.9 | 13 | 1 | 0.31 |
| 3.5 | 12 | 2 | 0.33 |

2,400 frames each, ten tight spots.

## Independent review

One review of Wanderlust `68af7e8` and Atum World `ba75c89` by a different model. It held the batch for one fault and listed seven smaller ones. All were confirmed in the code and fixed:

| Found | Now |
| --- | --- |
| A trip saved on a pier bench could trap the player there | Steps to the nearest open floor, tested with a trip in the old form |
| The key guide and display could appear in photos | Hidden until the picture is taken. Two photos taken by key and opened |
| Two photos in one second shared a name | Separate names, and quitting waits for the file |
| A character hidden in a tight corner came back invisible after a swap | Shown again, tested |
| Coffee could be picked up with a snack still in the hand | Waits |
| Steering carried over into a loaded trip | Starts straight |
| The exposure meter's test could not fail | Fails when the meter is removed |
| Stale H key in the README, an untested bench offset, an old-save test that kept a new field | Corrected. The build stops if the bench numbers differ |

The review also noted two inputs that could break the engine's camera and lens cutter in another game. Both are guarded and tested.

A longer gameplay test then exposed an older fault: [an assisted departure could lock with a passing car for good](../../../../docs/godot-traffic.md#pulling-out--23-december-2026).

## The package

The first 0.3.2 package had no clouds: its two sky pictures had an ending that the Mac export leaves out. Every check above runs from the project folder, so none of them saw it; drawing the views from the packaged app on the MacBook did. The build now stops if a data file would be left out.

The corrected package is built from `52925dd`. Malibu-M3.zip SHA-256: 28b3458774687538cf0b7f410f16b4f8b31c8280526eeaf96d3293af37724314. On the MacBook Air M2 the signed app drew all 15 views in full quality and Economy without an error or warning, within 0.2 % of the Mac mini's. A copy of the owner's saved trip loaded and drove. Installed as Wanderlust · Malibu M3. The saved trip and the M2 app are untouched, and 0.3.1 is kept in `~/Wanderlust-0.3.2` on the MacBook.

## Not checked

By ear: horn and indicator tick. On the MacBook: frame rate and feel in the hand. Cars, sounds and small props are still modelled or synthesized.
