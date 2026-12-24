# Where the work stands

- **Works, 24 December 2026:** Highway 1 from Rocky Creek past Point Sur to Andrew Molera State Park, three stretches of about 4 km each, driven without a stop. Surveyed ground at 2 m, Bixby Creek Bridge and Rocky Creek Bridge of 1932, the bridge over the
  Little Sur River of 1953, the sea, 47,169 trees on their own ground and the scrub where a laser saw them, hills out to 24 km, the Model Y, five other makes in the traffic, 15 parked cars and six visitors at Bixby Creek, and sound. The second and the third stretch were
  made by the tools alone, out of their line on the map: nobody measured anything in them by hand, except that a look from above gave Point Sur's rock, 1.1 km off the road, ground of its own (`more` in
  `sources/road/onward.json`). [Eighteen views](docs/views.webp).
- **The lines between them:** both sides know the lane within 0.08 m at the first line, and its height within 0.025 m at both. The car drives itself over them, at most 0.33 m and 0.015 m up in a frame, other cars go along, and one gets over on foot and
  out of a saved game (`tests/onward.gd`).
- **Checks:** `tests/start.gd` (every key, saves), `tests/crossing.gd` (over the bridge in 34 s, none of the four wheels more than 0.02 m off the road, the railing holds, one gets out on the bridge and walks under it), `tests/onward.gd`.
- **Speed:** `tests/seam_pace.gd` on an M2 with 8 GB at 1280 by 720, half a minute over a line. From Bixby Creek to the Little Sur River: 11.5 ms a frame, 99 of 100 within 22 ms, the longest 36. On to Point Sur, where scrub stands in the open and
  three stretches are there at once: 15.1 ms, 99 of 100 within 27 ms, the longest 222. Such single stops of 200 to 500 ms came at another place in most measurements, with 4 of 8 GB swapped out by other programs. That
  they come from the full memory is likely, not proven. It takes 1.0 GB of pictures and 0.6 GB of shapes there.
- **Play it in a browser:** https://nms-mac-mini.tail349cbf.ts.net:8449/ on the tailnet, from a copy in `~/Wanderlust-native/play-bixby` on the Mac mini. `update.sh` there takes this folder's newest state.
- **Engine:** Atum World `main` since its pull request 47. `atum.lock.json` names the commit.

## Next

1. The road goes on: Molera, Big Sur and some 95 more to Malibu, where the older native build of Wanderlust waits. Each takes six minutes of machine time and a look.
2. **To be decided before that:** a stretch is 31 to 52 MB of game data, so the whole road is over 3 GB. That is too much for this repository. The sources are enough to make it again, so the data can stay outside Git.
3. Birds that one also sees.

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
- The bridge over the Little Sur River: year, spans, length and widths are the inventory's, place and height the laser's. Which span is the long one, the depth of the beams, the columns and the pattern of the railing are reckoned, not seen.
- The national inventory knows some viaducts of 1986 along the slope that the map does not mark as bridges. They are drawn as road on the ground.
- Under trees the ground has the colour of the open ground around (`floor.webp`). What really lies there, needles and leaves, no photograph from above shows.
- Nobody stands and nothing is parked south of Bixby Creek yet: that takes marks on a photograph.
- At Andrew Molera State Park the road ends for now, and only the hills go on.
- The light station on Point Sur and all other houses south of Bixby Creek are plain blocks of the map's outlines, most with a guessed height. The tower has no lantern and does not flash.
