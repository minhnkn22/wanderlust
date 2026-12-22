# People · 23 December 2026

[Feature notes](../../../../docs/godot-people-look.md). Atum World candidate
f0571af on feat/people, pinned in godot/atum-world.lock.json.

- before-after.webp: feat/people's parent above, this work below. Barista,
  serving, terrace staff, both players, a pier local.
- economy.webp: the same six with `--economy`.
- cost.txt: median frame interval with the work, with standard materials, and
  with the sun's shadow filter at medium (shadow3) and high (shadow4). Modes
  alternate inside one process. High was rejected on cost.
- views.json: the 15 standard views, all matching their recorded pixels.

Clean build: 36 s, bakes included. Native suite: three shards exit 0. npm
test: 116 of 116 checks that need no browser. Fourteen portraits, no engine
errors. Standard views: no errors and no Metal fence timeouts. Rendered checks
on Metal: skin returns 1.06 of what paint does, the shadow edge is red by
0.042 and blue by 0.000, hair varies 0.040 across its strands and 0.001 along.

Two shader constants were eased after the clean build: the red of the shadow
edge and the weight of distant hair. Portraits, views and suites were repeated
with them. cost.txt and economy.webp were not. Economy does not use that shader.

Not measured: the 16 GB MacBook Air. Not packaged.
