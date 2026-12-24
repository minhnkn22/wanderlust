# Where the work stands

- **Works, 24 December 2026:** the coast of Bixby Creek, 4.8 by 4.8 km of surveyed ground at 2 m, 2.9 km of Highway 1, 3.6 km of the old Coast Road, Bixby Creek Bridge and Rocky Creek Bridge, both of 1932, the sea, 22,326 trees and the scrub where a laser saw
  them, hills out to 24 km, the Model Y, five other makes in the traffic, sound, and 15 parked cars where a photograph of 4 June 2024 shows them, and six visitors where it has small dark figures. The visitors look round, talk and take pictures of the bridge. One hears the sea along its real shore, muffled behind the edge of a cliff, the wind in the plants, and nine kinds of birds that live here. The highway lies under its real yellow line. [Nine views](docs/views.webp).
- **Checks:** `tests/start.gd` (every key, saves), `tests/crossing.gd` (over the bridge in 33 s, none of the four wheels more than 0.02 m off the road, the railing holds, one gets out on the bridge and walks under it).
- **Speed:** `tests/pace.gd` on an M2 with 8 GB at 1280 by 720: 12 to 14 ms a frame, 99 of 100 within 20 to 25 ms, worst 33 to 50 ms, with 26 cars driving and 15 parked. The runs differ by a millisecond or two with the traffic. With Chrome busy beside it, 19 to 21 ms, with and without the new sounds alike.
- **Play it in a browser:** https://nms-mac-mini.tail349cbf.ts.net:8449/ on the tailnet, from a copy in `~/Wanderlust-native/play-bixby` on the Mac mini. `update.sh` there takes this folder's newest state.
- **Engine:** Atum World's branch feat/coast-sound, on `main` with its pull request 42. `atum.lock.json` names the commit.

## Next

1. The way here from Malibu, and back.
2. Birds that one also sees.

## Known to be wrong or missing

- The sea stands at its mean level all day. The tide there runs from 0.04 to 1.67 m. The air is a stand-in: AERONET has the real one.
- The six visitors are small dark figures of a few pixels on the photograph, and could be boulders. Who they are, where they look and what they do is chosen: `sources/people.json` says so. They stay where they are, and nobody speaks to you.
- The parked cars stand and lie as photographed, light or dark. Their makes, and which end is the nose, are chosen: `sources/parked.json` says so. 26 cars drive, about as many as the photograph has, without the queue at the roadworks of that day.
- The strip of asphalt beside the lane in the turn-outs is drawn as gravel.
- Which kind of plant stands where is a guess from height, tone and distance to the sea. Missing though often reported here: Pride of Madeira (the purple spikes beside the bridge), blueblossom, monkeyflower, Monterey pine.
- Rocky Creek Bridge: the arch, its columns and the towers are where the laser saw them. The widths of its ribs, the piers at both ends and the ledges on the towers are judged from one photograph and the span.
- The bank at the north end of Rocky Creek Bridge rises beside the road like a block: the ground keeps the steps of its grid.
- The birds are heard and not seen. Their voices are recorded in central California, which of them lives here leans on sightings within 6 km, how loud and how often they sing is chosen. Nobody has listened to the mix: it was judged by levels and spectrograms.
- Waves are 1.6 m high all day, for the eye and the ear, and a breaker that one hears is not one that one sees. Their loudness follows a line of ours through published spectra, with the distance to the break assumed, and above 1.5 m it is guessed from lower ones.
