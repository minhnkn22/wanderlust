# Take your time · checks

2 January 2027, on Atum World's `main` at `37363c6d`, with [#147](https://github.com/anka-ventures-labs/atum-world/pull/147), [#145](https://github.com/anka-ventures-labs/atum-world/pull/145) and [#146](https://github.com/anka-ventures-labs/atum-world/pull/146). What was built stands in the [log](../../../DEVELOPMENT_LOG.md).

## The game without a picture

Headless Godot 4.7.2 on Linux, 30 steps a second. `tests/checks.json` lists them all.

- `take_time`: nine parts, from the bed to the picture at Bixby and the stop at Fort Point.
- `whole_day`: bed to hotel, 738.931 km driven by itself and 127.59 m walked, no rescue. The battery never went below 11 %.
- An independent review of the branch found no blocker and ten smaller faults. All were mended.

## The layer over the picture

`tests/web_layer.mjs` in Chrome on an M2: all parts passed in 60 s, by mouse, keys and finger, in every window size.

## The last room and the shaders

The autopilot stood in the door of the hotel room in the browser and passed without a picture. `take_time room` now counts the places that the search looks at (under 400; it was 700 to some thousands) and runs with the suite. The step asks for 3.0 m from the window and no longer 2.6.

`tools/story_programs.json.xz` holds 1,502 programs, recorded in Chrome in the town, at every stop by day and at dusk and in the hotel, at pixel densities 1 and 2. 177 KB.

## Played in Chrome

2 January 2027, M2, 1440 by 667, built at `88d8d771`. Other programs used the same graphics chip during the first two rows.

| Part | Frames | Half under | 95% under | 99% under | Longest | Shaders missed |
| --- | --- | --- | --- | --- | --- | --- |
| Room, house, car, Dewey Street | 3,933 | 33.3 ms | 50 ms | 66.7 ms | 150 ms | 0 |
| Streets toward the café | 5,207 | 16.7 ms | 33.4 ms | 50 ms | 100 ms | 0 |
| Pacific Coast Highway with 155 mph set (22 to 93 reached between bends) | 3,836 | 16.7 ms | 16.8 ms | 16.8 ms | 50 ms | 41 |

With the old list the longest picture in town took 1.57 s. By G alone: house, host, car, breakfast for $20.13, and at the end Bush Street, the desk, the stairs and the window with the end card. Those two parts were joined by N.

## The release

`v-5902b766769a`, built from `5775a422`. In Chrome: with 60 mph set the car parks at the hotel and the traveller goes in, and a film that the player gave up at second 50 went on from there. YouTube's player gives up after about 50 s in Chrome without a window, on an empty page of ours too. It has not been watched for longer in an ordinary window.

A trip saved in `v-1a1729f4c787` opened in the new version at its place, with its money and its steps. The film comes once.

After the last change in the game: `story` 209 checks, `pull_in` 31, `quiet_drive` 46, `take_time` `controls` 39, `follow` 9, `cafe` 7, `view bixby` 7, `view fort-point` 7 and `room` 7. The layer's checks passed in 62 s.

To publish where the disk is short: copy the place to the machine that built the page, run `publish.mjs` there, copy back only what is new, and `versions.json` and `index.html` last.
