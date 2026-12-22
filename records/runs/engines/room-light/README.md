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
116 checks that need no browser. Economy: 15 views, exit 0. One Metal fence
timeout was logged in a timing run and none in the captures.
