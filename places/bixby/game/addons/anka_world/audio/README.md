# Audio

Real recordings, played where and when the thing happens. The game supplies
the recordings, the recipe and the events. The optional [impact kit](impact_kit/)
uses synthesized stand-ins for collisions, breaking materials and blasts.

| File | Does |
| --- | --- |
| `../../../tools/sound_bank.py` | Cuts, cleans, loops, splits and levels recordings from a recipe, and packs them with their credits |
| `bank.gd` | Reads the pack, shares streams, never plays the same take twice in a row, turns dB(A) into a playback level |
| `bed.gd` | One continuous sound that eases to a level, and stops when it cannot be heard |
| `voices.gd` | Short sounds from a fixed set of players, quieter by 6 dB for each doubling of distance |
| `acoustics.gd` | Opt-in spatial acoustics through `voices.gd`, `bed.gd` and `place_sound.gd`: air-temperature arrival delay, ray-budgeted wall occlusion and openings (shared with `stealth/senses.gd`), slow five-space reverb (`AudioEffectReverb` / `Area3D`), close blast ducking and dullness with a comfort toggle, and quiet web degradation |
| `passes.gd` | Recorded cars going by, started so that the loudest moment falls when the car is nearest |
| `outdoors.gd` | One bus for everything outside, with a low-pass that closes behind glass and walls |
| `car_sound.gd` | Everything a car sounds like, inside and beside it: tyres dry and wet, wind, motor, rain on the roof, doors, windows, wipers, indicators, knocks. It watches a `vehicles/car.gd` |
| `air_sound.gd` | Wind, rain, leaves and crickets, as loud as it blows and rains |
| `place_sound.gd` | What is heard in one place, from a list beside its data: things that hum, and things that happen now and then at one of several spots. Quieter with distance, gone beyond its reach, duller through walls |
| `coast_sound.gd` | The sea along its real shore: louder with higher waves by a measured law, muffled behind a cliff's edge, single breakers as often as waves of that length fall. The shore comes from `tools/landscape/shore.py` |
| `fall_sound.gd` | Waterfalls, as loud as their water has power: a millionth of it becomes sound, reckoned from two published measurements and good to some 5 dB. An edge in the way muffles them as it does the sea. With `assets/sounds/falling_water` and the falls of `tools/landscape/falls.py` |
| `calls.gd` | Birds that each live in one patch of ground, sit where their kind sits, sing a few songs and move on |
| `radio.gd` | Music, one piece at a time, with a soft change that does not dip and the credit that its licence asks for |
| `footfall.gd` | When a drawn shoe lands, from the pose and not from a timer |

## Make a bank

```sh
GODOT=/path/to/godot python3 tools/sound_bank.py recipe.json recordings/ out/
```

The head of `sound_bank.py` documents the recipe. Every source needs a title,
maker, license and page, and those travel in the index, so credits cannot be
lost. Godot packs to QOA, about a fifth of the size of plain samples. Put
`out/NAME.json` and `out/NAME.bin` where the export filter picks them up.

## Mix by how loud things are

Every clip is brought to one K-weighted loudness, so a number in a script is
the level in dB(A) a meter would show: 67 in a car at 70 mph, about 50 for a
footstep, 68 for a car at 50 km/h passing 7.5 m away. `Bank.gain` plays 72 as
recorded and pulls the range together by 0.6. Look levels up before
adjusting by ear, and change one number for one sound.

```gdscript
var bank := Bank.open("res://data/sounds.json", "res://data/sounds.bin")
var out := Outdoors.setup()
var rain := Bed.new(bank, "rain", player)      # player.bus = out
rain.set_level(41.0 + 22.0 * amount, delta)
voices.listener = ear
voices.play("step_sand", 50.0, shoe)
passes.update(delta, ear, {id: car_position}, loss)
Outdoors.muffle(closed, delta)                 # 0 open, 1 shut glass
```

`tests/anka_audio.gd`, `tests/anka_acoustics.gd`, `tests/anka_coast_sound.gd`, `tests/anka_falls.gd` and `tests/sound_bank.py` check it without recordings.

## A coast, and birds

```gdscript
coast.setup(bank, shore, land)                 # shore: the .json of tools/landscape/shore.py, land: anything with height_at(x, z)
coast.swell(1.6, 110.0)                        # metres high and long, as the drawn sea has them
coast.sync(delta, ear, loss)
calls.setup(birds, kinds, growth.perches)      # birds: a bank such as assets/sounds/central_california, kinds: its calls.json
calls.sync(delta, ear, {"day": rig.day, "rain": rain, "loss": loss})
```

30 m from the break surf has 62.6 + 17.7 log10(height in metres) dB(A). That line is ours, through the spectra that [Tollefsen and Byrne,
2011](https://jcaa.caa-aca.ca/index.php/jcaa/article/view/2485) measured on a cliff 6 m high, 20 m from the high-water mark, with waves of 0.4 to 1.5 m. We read the bands off their figure
and weighted them with A, and it goes through the four sums within half a decibel. That the waves broke 30 m away is assumed, and above 1.5 m it is guessed. What an edge takes is Maekawa's
rule with the 20 dB at most of ISO 9613-2, for 500 Hz and 4 kHz. At Bixby Creek, with 659 pieces of shore, that is within 0.4 dB of looking at every metre of ground; 0.2 ms a frame, a round of the shore in 2.5 s, and 26 ms once
after a jump.

Each row in `shore.shore` is `[x, z, metres, exposure]` in the current frame. Length is positive. Exposure runs from 0 for a sheltered breaking line to 1 for a fully exposed one. For a long coast on triangulated ground, set `shore.incremental` to true. The first `sync` and the first after a jump then start a round on the usual ground budget. A ray finishes before the budget is checked. The level becomes audible when that first round finishes. An explicit `listen(ear)` still completes the whole round at once. Passing an empty shoreline to `carry_over` stops the previous beds and breakers.

Limits: no echo from walls or occlusion by buildings unless `acoustics.gd` is attached, and one listener. Breakers fall as often as the waves do, but not when a drawn one does.
`passes.gd` handles cars that go by, not one keeping pace with the listener.

## Spatial acoustics (`acoustics.gd`)

All acoustic processing is off until a game creates an `Acoustics` instance, gives it a wall ray callback and attaches it to `voices` (and optionally to `Bed`s; `PlaceSound` forwards `voices.acoustics` to its beds automatically):

```gdscript
const Acoustics := preload("res://addons/anka_world/audio/acoustics.gd")

var acoustics := Acoustics.new()
acoustics.ray = my_wall_ray                    # func(from: Vector3, to: Vector3) -> bool or Dictionary
acoustics.temperature_c = 18.0                 # speed of sound = sqrt(1.4 * 287.05 * (T + 273.15))
acoustics.setup()
voices.acoustics = acoustics
# Each frame:
acoustics.sync(dt, ear_position)
```

A world that shifts its origin (`onward/road.gd`) calls `acoustics.carry_over(by)` once, beside `voices.carry_over(by)`. A sound still on its way then arrives from the right place.

### What it does

- **Propagation delay:** One-shots farther than `delay_min_distance` (default 25 m) wait `distance / speed_of_sound(temperature_c, humidity)` before starting; closer sounds start immediately. Continuous `Bed`s and looping clips never queue a propagation delay and never adjust `pitch_scale` or seek when the listener moves, so long sounds do not drift.
- **Walls, openings and ray budget:** Uses the game's `ray(from, to)` callback (`bool` or Godot `Dictionary` hit; optional hit keys `"position"`, `"transmission"` 0..1, `"block"` 0..1, `"hardness"` 0..1, `"material"`/`"surface"`). When the direct line is blocked, diffracted two-segment probes search around corners, through openings/arches and over low walls so partly covered sources sit smoothly between open and solid. All active voices share one per-frame `ray_budget` (default 16), prioritized unprobed first, then nearest and loudest first, with frame-rate-independent exponential smoothing (`occlusion_rate`, default 8/s) and band hysteresis so walking round a corner never snaps.
- **Place echo:** Casts 9 listener rays round-robin (8 horizontal + 1 straight up, at `reverb_probe_interval := 0.06` s) to measure openness, ceiling height and surface hardness, and blends continuously across five presets (`field`, `yard`, `street`, `arcade`, `room`) with slow smoothing (`reverb_rate := 1.2`) and a capped predelay slew (`reverb_predelay_slew := 12.0` ms/s) to prevent pumping. Disables the `AudioEffectReverb` when dry (`wet <= 0.004`). Call `probe_environment_now(ear)` after a teleport or load, or `configure_reverb_area(area, preset, amount, uniformity)` to use Godot's native `Area3D` reverb zones (set `probe_reverb = false` if `Area3D` zones own all reverb).
- **Close blast response (comfort toggle):** A sound arriving above `blast_threshold_db` (default 96 dB(A)) — or an explicit `acoustics.blast(at, level_db)` — briefly ducks (`blast_max_duck_db := 14.0` dB) and dulls (`blast_min_cutoff_hz := 900.0` Hz) the air bus and recovers exponentially (`blast_decay_rate := 1.6`/s). No tinnitus tone is synthesized. Setting `acoustics.blast_effect = false` immediately clears and disables both ducking and dullness.
- **Room zones and openings (`add_rooms`, `add_building`, `room_at`, `room_step`, `room_loss_between`):** Register room XZ polygons (with optional `storey: [low, high]` bounds, `shut` / `open` exterior dB(A) muffling, `step` footstep clip name, and an `opening_fn(room) -> 0..1` callback — or pass an `interior/rooms.gd` building directly via `add_building()`). While the listener is inside a room, exterior sounds and the `Outdoors` bus muffle smoothly according to door openness, while indoor sounds in the same room stay clear; stepping outside muffles indoor sounds inside the room instead. `carry_over(by)` shifts room polygons with the world origin. Zero cost when no rooms are registered.
- **Venue soundscapes (`place_sound.gd` `setup_venue`):** Loads a venue's `"heard"` list of continuous beds, point one-shots, line-segment emitters (`[[x1,y1,z1], [x2,y2,z2]]`), and named extra banks (retried automatically if a bank arrives later). When `loss` is omitted in `sync(dt, ear)`, reads room-boundary muffling straight from `voices.acoustics`. The fourth number, `sync(dt, ear, NAN, glass)`, is what the closed windows of a car take from everything outside it, with or without rooms. Walls are taken off once, by the acoustics that follow each sound; `voices.play(…, {"inside": true})` says that one is in the same room as the ear.
- **Guard and player agreement:** `stealth/senses.gd` shares `Acoustics.WALL_ATTENUATION` (0.55), `is_clear()`, `wall_reach_factor()`, `probe_occlusion()` and `travel_time()` (one-way dependency `stealth -> audio`, same `Basics` layer, no module cycle). Pass `acoustics.occlusion_cfg()` as `cfg` to `Senses.hear_ray()` and `Senses.sound_delay()` so guards and the player agree on walls, openings and air temperature.

### What Godot already does natively (and what is built here)

- **Used natively:** `AudioStreamPlayer3D` stereo panning (`panning_strength`), Doppler (`doppler_tracking`, left to each game/player to opt in), `AudioEffectReverb`, `AudioEffectLowPassFilter`, `AudioEffectAmplify`, `AudioEffectHardLimiter` (`Bank.protect()`), and `Area3D` reverb bus routing (`configure_reverb_area()`).
- **Why wall dullness uses filter buses instead of `attenuation_filter_cutoff_hz`:** Verified empirically in Godot 4.7.2: `AudioStreamPlayer3D.attenuation_filter_cutoff_hz` scales with Godot's own distance attenuation model and is bypassed when `attenuation_model == ATTENUATION_DISABLED` (which `voices.gd`, `place_sound.gd` and `bank.gd` rely on for K-weighted dB(A) dynamic-range compression). Therefore wall dullness routes spatialized voices through five graduated `AudioEffectLowPassFilter` bands (`AcousticsOcc0..4` at 20500, 8500, 3600, 1500, 650 Hz) into `AcousticsAir` (`AudioEffectReverb` -> blast `AudioEffectLowPassFilter` -> blast `AudioEffectAmplify` -> `Master`). External buses such as `Interface` and `Music` are not in `spatial_buses` and stay untouched; call `route_bus()` or `duck_bus()` to opt other buses in.

### Web export behaviour

Godot 4 web exports default to `AudioServer.PLAYBACK_TYPE_SAMPLE` (`audio/general/default_playback_type.web`), which plays through browser Web Audio nodes and bypasses Godot bus effects. In Sample mode (`is_web_sample_mode()`):
- **Still active:** propagation delay, wall volume attenuation (smooth around corners and through openings), voice-level blast ducking (`sample_duck_db()`), ray budgeting and 3D panning.
- **Quietly degraded:** occlusion filter buses, `AudioEffectReverb` (reverb ray probing is skipped to save browser CPU) and blast low-pass dullness are bypassed without errors or warnings. Inspect `acoustics.capabilities()` to see what is active.
- **Full DSP where the page streams anyway:** `audio/general/default_playback_type.web=0` (Stream) keeps every filter. One that plays samples can still opt in: set `acoustics.web_use_stream = true` (recommended only with threaded web exports or tuned output latency) to set `AudioServer.PLAYBACK_TYPE_STREAM` on acoustic voices and keep bus filters and reverb active.

### Alternatives considered

- **Steam Audio Godot bindings (`stechyo/godot-steam-audio`, `V-Sekai/godot-steamaudio`, `undomick/godot-nexus-resonance`):** MIT bindings over Valve's Apache-2.0 Steam Audio (Phonon) native SDK. Not used because `addons/anka_world` is pure GDScript with zero GDExtension/native binary dependencies and must run in single-threaded web exports and any Godot 4.7 project without per-platform binaries or static mesh baking.
- **Spatial Audio Extended (`Danikakes/spatial_audio_player_3d`, MIT):** Pure GDScript drop-in `AudioStreamPlayer3D` replacement with raycast room reverb, wall occlusion, acoustic materials and propagation delay. Not used directly because it replaces `AudioStreamPlayer3D` nodes and couples directly to `PhysicsRayQueryParameters3D` per player rather than sharing a budgeted game ray callback across pooled `Voices`/`Bed`s, integrating with `Bank` dB(A) mixing and `stealth/senses.gd`, or degrading quietly under web Sample playback.

### Cost and limits

- Measured cost for 32 active voices (`ray_budget = 16`, reverb probing active, 300 ticks at 60 Hz on the shared 7.6 GB Linux host): median `0.41–0.67 ms`, mean `0.43–0.94 ms`, p95 `0.63–2.23 ms` (spread reflects concurrent host load noise; ray cost is capped by `ray_budget` plus at most one environment ray per `reverb_probe_interval`).
- Limits: one listener; occlusion is stepped into 5 octave filter bands (level is continuous); multi-bounce reflections, portals across arbitrary multi-room mazes and real-ear subjective tuning are not modelled — nobody has listened to it yet, only offline `AudioEffectCapture` levels and spectra have been verified.

## Load loops when audible

```gdscript
var bed := Bed.new(bank, "wind", player, true)
bed.set_level(level_at_ear, delta, 7.0, 1.0, muted)
bank.sweep(delta)
```

The optional fourth constructor argument gives packed and deferred banks the
same lazy bed. Existing local beds still load on construction. A lazy bed reads
only at audible gain, releases its dedicated player's stream after fading to
silence and stops immediately when muted. On unmute supply the level again.
The game can skip computing sources while muted. Use `voices.silence(muted)`
for one-shots. No global bus state changes here.

Call `bank.sweep(delta, interval, minimum_bytes)` once per bank per frame.
Defaults are 30 seconds and 65,536 packed bytes. It returns the number dropped.
Any reference outside the cache pins a take, including a live playback.
Call `voices.release_idle()` occasionally to detach finished pooled players.
After freeing players and draining the mixer use `bank.sweep(0, 0, 0)` to
drop even small unused takes. Pending deferred requests still complete.

A sweep visits cached takes and snapshots their keys. Between sweeps it only
advances a clock. Local reads are synchronous for one whole clip. A cold
large clip can hitch. This is a cache policy for short packed recordings,
not continuous disk streaming. `tests/anka_audio.gd` uses synthetic loops and
passing sounds, including mute, live retention, eviction and exact reload.
