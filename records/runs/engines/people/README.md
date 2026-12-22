# People · 23 December 2026

[Feature notes](../../../../docs/godot-people-look.md). Atum World candidate
5843fce on feat/people, pinned in godot/atum-world.lock.json.

- before-after.webp: feat/people's parent above, this work below. Barista,
  serving, terrace staff, both players, a pier local.
- economy.webp: the same six with `--economy`.
- cost.txt: median frame interval with the work, with standard materials, and
  with the sun's shadow filter at medium (shadow3) and high (shadow4). Modes
  alternate inside one process. High was rejected on cost.
- views.json: the 15 standard views, all matching their recorded pixels.

All of the above come from one clean build of the reviewed revision, bakes
included (44 s). Native suite: three shards exit 0. npm test: 116 of 116
checks that need no browser. Standard views in full quality and Economy, and
14 portraits in each: no engine errors and no Metal fence timeouts. Rendered
checks on Metal: skin returns 1.06 of what paint does, the shadow edge is red
by 0.042 and blue by 0.000, hair varies 0.040 across its strands and 0.001
along. The cast check also passes as an Intel process, so the mesh
fingerprint made on Apple silicon holds in both halves of the Mac app.

Not measured: the 16 GB MacBook Air. Not packaged.

## Independent review

Astra reviewed f0571af and c57bfac and fixed one blocking defect and several
smaller ones in Atum World f08ba21 and the commit after c57bfac. Belt weave,
its one open finding, is fixed in 5843fce. These are the reviewer's own
checks, made before the final pin.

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
  as the pose so the cup appears. The upper row of before-after.webp predates
  that correction. No installed-app or MacBook test in this review.
