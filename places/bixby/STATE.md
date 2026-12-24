# Where the work stands

- **Works, 24 December 2026:** the coast of Bixby Creek, 4.8 by 4.8 km of surveyed ground at 2 m, 2.9 km of Highway 1, 3.6 km of the old Coast Road, Bixby Creek Bridge and Rocky Creek Bridge, both of 1932, the sea, 22,336 trees and the scrub where a laser saw
  them, hills out to 24 km, the Model Y, traffic and sound. [Eight views](docs/views.webp).
- **Checks:** `tests/start.gd` (every key, saves), `tests/crossing.gd` (over the bridge in 41 s, none of the four wheels more than 0.04 m off the road, the railing holds, one gets out on the bridge and walks under it).
- **Speed:** `tests/pace.gd` on an M2 with 8 GB at 1280 by 720: 16 ms a frame, 99 of 100 within 25 ms, worst 31 to 47 ms, with 4.5 to 5.4 million triangles. The runs differ by a millisecond or two with the traffic. The ground at 4 m took 13 to 15 ms.
- **Play it in a browser:** https://nms-mac-mini.tail349cbf.ts.net:8449/ on the tailnet, from a copy in `~/Wanderlust-native/play-bixby` on the Mac mini. `update.sh` there takes this folder's newest state.
- **Engine:** pinned to the branch `feat/landscape` of Atum World, not yet merged. Run `python3 engine.py landed ENGINE` when it is.

## Next

1. Merge the engine's branch and this one.
2. Parked cars and people in the turn-outs.
3. The way here from Malibu, and back.

## Known to be wrong or missing

- The sea stands at its mean level all day. The tide there runs from 0.04 to 1.67 m. The air is a stand-in: AERONET has the real one.
- No parked cars and no people in the turn-outs, where there are always some. No paint there, and a gap in the edge line where a turn-out meets the road.
- Which kind of plant stands where is a guess from height, tone and distance to the sea. Missing though often reported here: Pride of Madeira (the purple spikes beside the bridge), blueblossom, monkeyflower, Monterey pine.
- Rocky Creek Bridge: the arch, its columns and the towers are where the laser saw them. The widths of its ribs, the piers at both ends and the ledges on the towers are judged from one photograph and the span.
- The bank at the north end of Rocky Creek Bridge rises beside the road like a block: the ground keeps the steps of its grid.
- No birds, no wind in the plants that one hears.
