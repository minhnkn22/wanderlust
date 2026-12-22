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

## Independent review

Atum World f08ba21 adds version 2 mesh fingerprints. The coordinator owns
the pin update and must regenerate the bakes. While that pin was pending,
the build and check scripts staged the upstream people directory into their
temporary output directories after copying the game. The checkout's engine
snapshot was unchanged.

- Godot 4.7.2 on the M2 mini. Compatibility previously failed to compile
  all three variants at `textureQueryLod`. The rendered cast test passed on
  Compatibility with zero cloth aprons. Forward+ used two. Economy used zero.
- The engine suite including the Python map fixture passed. Metal returned
  the same skin and hair readings as above. The three headless game shards
  passed. A separate test replaced one bake with another character's,
  removed one, supplied a version 1 bake and omitted a derived normal map.
  All four characters fell back, with painted aprons on both staff.
- A local Mac review export included 45 new maps, seven bakes and the
  Microsoft notice. Godot loaded the exported PCK for the cast test and
  14 portraits on Metal. The serving view now sets the paid order as well
  as the pose so the cup appears. The comparison sheets above predate that
  fixture correction. No installed-app or MacBook test in this review.
