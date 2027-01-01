# Take your time · checks

2 January 2027, on Atum World's `main` at `37363c6d`, with [#147](https://github.com/anka-ventures-labs/atum-world/pull/147), [#145](https://github.com/anka-ventures-labs/atum-world/pull/145) and [#146](https://github.com/anka-ventures-labs/atum-world/pull/146). What was built stands in the [log](../../../DEVELOPMENT_LOG.md).

## The game without a picture

Headless Godot 4.7.2 on Linux, 30 steps a second. `tests/checks.json` lists them all.

- `take_time`: nine parts, from the bed to the picture at Bixby and the stop at Fort Point.
- `whole_day`: bed to hotel, 738.931 km driven by itself and 127.59 m walked, no rescue. The battery never went below 11 %.
- An independent review of the branch found no blocker and ten smaller faults. All were mended.

## The layer over the picture

`tests/web_layer.mjs` in Chrome on an M2: all parts passed in 60 s, by mouse, keys and finger, in every window size.
