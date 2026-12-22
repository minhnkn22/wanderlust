# Room light · 22 December 2026

[Feature notes](../../../../docs/godot-room-light.md). Atum World candidate on
feat/bounce-light, pinned in godot/atum-world.lock.json.

- before-after.webp: `--no-bounce` left, room light right, same build. From
  the top: counter 14:00, window, tables, canopy, counter 21:00, canopy 21:00.
- cost.txt: median milliseconds with everything, without lamps, without the
  volume, and without both.
- views.json: the 15 standard views, all matching their recorded pixels.

Rendered form factors on Metal: canopies 0.99 and 0.97, turned shed 0.94 and
0.85, sealed room 0.0000. Native suite: three shards exit 0. npm test: 116 of
116 checks that need no browser. Economy: 15 views, exit 0.

Metal fence timeouts follow load on this 8 GB Mac. Captures sharing it with
three test shards logged 11 (standard) and 2 (Economy), with every view still
valid. Four captures run alone straight after, two with the room and two
without, logged none. The café views in the repeats differ by at most 0.002%.

## Independent review

Astra found and fixed two serious defects. Returning after dark could show
stale daylight for 305 frames: it now settles in 46 without showing it.
Economy ran all 20 lamps: it now keeps the original two. The native suite,
captures and form factors were repeated with both fixes and the engine pinned
at c6f2bfe. cost.txt and before-after.webp predate them.

Open: the pastry case shares a glass material cached before the room is
known, so its pane keeps the standard shading. Standalone checks repeat in
each shard. After a time jump made indoors, surfaces use the sky field until
the room is solved again, 46 frames in the review's reproduction.
