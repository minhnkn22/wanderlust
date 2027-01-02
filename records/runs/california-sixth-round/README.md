# The sixth round of the engine under California

2 January 2027. Playtest `v-162d4fd6d029`, Atum World `2dd1484d` (from `265a36eb` through the sixth round `c9161146`, plus [#155](https://github.com/anka-ventures-labs/atum-world/pull/155) and [#156](https://github.com/anka-ventures-labs/atum-world/pull/156), landed on Atum World `main` at `9ee30b25`). One system at a time; what is worse than ours stays ours.

## 1. The pin alone

Nothing of the game changed. It compiled, and ten of the 64 checks had passed (`trip`, `pull_in`, `saves`, `fort_point`, `start`, `streets_solid`, `crossing`, `road_ahead`, `roadside`, `story`) when the run was stopped: the engine had moved on by then, so the whole list ran on the final state instead.

## 2. What the engine had worse than we

Found by reading both side by side, by running the engine's own tests (each seen failing first), and by measuring audio in Chrome. All seven are fixed in Atum World, not here ([#155](https://github.com/anka-ventures-labs/atum-world/pull/155) and [#156](https://github.com/anka-ventures-labs/atum-world/pull/156)).

| Where | What one would have noticed |
|---|---|
| `onward/corridor.gd` | A fast car, or one that stopped behind the circle, stayed at the end of a road for good |
| `audio/place_sound.gd` | The café as loud through closed windows of the car as through open ones |
| `audio/place_sound.gd`, `bed.gd` | Walls taken off twice: the street almost silent from the bed by the window |
| `audio/acoustics.gd` | On a page that streams its sound (`default_playback_type.web=0`), no wall made anything duller, only quieter: streamed sound was taken for samples. Found in Chrome |
| `streets/driver.gd` | With a speed held, the car went on after it had arrived by itself |
| `interior/rooms.gd` | A house built in one frame, though asked to do it gently |
| `interior/rooms.gd` | The eye went into the wall over a door, as no scene could say where that is |

## 3. What is the engine's now

| Ours before | Now | Lines less here |
|---|---|---|
| `story/approach.gd` | `streets/parking.gd` `approach_before()` | the whole file |
| + and -, the pedal that holds a speed | `streets/driver.gd` `nudge_cruise()`, `set_cruise()`, `cruise_hold` | 25 |
| The search for a bay in three circles, `story/pilot.gd` | `ride.pull_in(…, {"progressive": true, "max_bay_distance": …})` | 7 |
| Which charger to stop at, `journey.gd` | `streets/wayside.gd` `ahead()` | 55 |
| Bringing over trips of the older games, `older.gd` | `Keep.import_legacy()` | 10 |
| Rooms and the sounds of a place, `story/heard.gd` | `audio/acoustics.gd` rooms and `place_sound.gd` `setup_venue()` | 45 |
| Where a road leads over into the next, `story/through.gd` | `onward/corridor.gd` | 40 |

New for the player: what sounds in another room, or in a house while one stands in the street, is behind a wall now (both quieter and low-pass muffled). The kitchen's fridge was as loud through the bedroom wall as beside it. A bay that somebody else takes while the car rolls up to it is exchanged for the next free one. Of two older trips the newest is brought over, whichever game it is from.

Two settings differ from the engine's. `gap_wait_max` is 0: a car that waits for a gap waits until there is one, as nobody would tell it to try again. Ducking after a loud blow is off.

## 4. What stays ours, and why

- **The houses** (`story/shell.gd` and the scripts of the two places). `interior/rooms.gd` would change nothing that one sees and risks what one does see: the lights, doors and walls of both were matched by eye.
- **Loading ahead and the black frame** (`story/through.gd` `ahead()`, `story.gd`). The engine's corridor wants two places in memory at a time. A telephone's browser does not have that much.
- **`older.gd`'s steps from version 1 to 2.** They go through the engine's `Keep` as they are; numbered steps would say the same in more lines.
- **The cues along the road.** The engine's ask for a plain distance, ours for a moving origin.

## 5. Checks

- **Headless suite:** all 64 tests of `tests/checks.json` passed on the Linux computer (`0` failures; `story` 212 checks, `through` 401 checks, `saves` 66 checks, `trip` 69 checks, `traveller` 78 checks, `cast` 93 checks, `approach` 64 runs, `under_doors` 10 checks, `side_road` 37 checks, and all `take_time` cases).
- **Atum World CI:** all 4 checks passed on [#155](https://github.com/anka-ventures-labs/atum-world/pull/155) and all 4 passed on [#156](https://github.com/anka-ventures-labs/atum-world/pull/156), both merged to `main` (`9ee30b25`); `engine.py landed` and `engine.py check` pass on `2dd1484d`.
- **Browser audio in Chrome on the M2 MacBook Air** (Web Audio `AnalyserNode` tap, 48 kHz, comparing RMS dB and 2.5–8 kHz vs 100–800 Hz spectral tilt):
  - Bedroom, door shut: `-58.6 dB` RMS, `-45.9 dB` tilt (2.5 dB stronger high-frequency roll-off than before #156).
  - Shared hall (`dewey:host`): `-57.7 dB` RMS, `-41.5 dB` tilt.
  - Street bay outdoors (`dewey:bay`): `-40.5 dB` RMS, `-33.6 dB` tilt (`+18.1 dB` louder and `+12.3 dB` brighter than indoors).
  - Bubuey's courtyard outdoors vs inside: `-40.0 dB` (`-38.5 dB` tilt) outdoors vs `-36.0 dB` (`-31.1 dB` tilt) inside.
- **Browser driving, cruise, parking, handovers, FPS and saves in Chrome on the M2 MacBook Air** (same built `../story/page` bundle published as `v-162d4fd6d029`, 0 console/page/WebGL errors):
  - `+`/`-` cruise control held `15 mph` (`6.48 m/s`), stepped down to `10 mph`, and held `20 mph` (`8.84–8.90 m/s`) across `north_000 -> north_001`.
  - `?drive=night` with real `G` autopilot drove down `city_nob_hill`, crossed into `sf_bush`, stopped for traffic, pulled into the Golden Gate Hotel bay, stopped cleanly (`speed: 0`, `cruiseMph: 0`), and stepped out (`crossed and arrived normally, no black world seen`).
  - Frame times (`180` frames): Dewey Street `p50 16.7 ms` (`p95 33.4 ms`), southern coast `p50 16.7 ms` (`p95 16.7 ms`, `max 16.8 ms`), Fort Point approach `p50 16.7 ms` (`p95 16.8 ms`).
  - Reloading a saved trip restored the exact scene, stretch, coordinates, clock and next stop with no chooser.
- **Visual review (Claude Opus 5.6, two passes):** GO for publishing. Checked the chooser (both Man and Woman), Dewey bedroom and street, Bubuey's doorway/interior/courtyard seat, southern coast, Fort Point, Bush Street day and night, and hotel room. Confirmed no rendering regressions; an A/B bonnet-view check with headlights on (`r6f_night_bush` vs released `v-777b019cccdf`) showed that the horizontal ground stripes on Bush Street at night are pre-existing and tied to headlights (absent when headlights are off). Noted a straight horizontal edge on the car shadow in the coast/Fort Point frames (unchanged shadow settings in this round, left for a later lighting pass).

Not driven again: the whole coast from end to end.
