# story

Shared host for data-driven story games (`Node3D`). A game keeps its data, place, custom step kinds, custom player or extra screens, and lets `addons/anka_world/story/` wire everything else.

| File | Job |
| --- | --- |
| `story_game.gd` | `Node3D` host: loads `manifest.json` and story JSON tables, runs `line` + `step_host` + `regard` + `schedule` + `clock`, spots/marks/notices/wait spots, player/camera/audio hooks, and coordinates `cast.gd`, `screens.gd` and `saves.gd` |
| `cast.gd` | Cast library (`People` or `StandIn`), world `Controller`s, and staged `Cinema.talk` conversations driving facial moods and talking (`people/face.gd`) and everyday gestures (`people/gestures.gd`) cleanly across hurry, skip and abort |
| `screens.gd` | `Loc`, `Keys`, `Settings`, `SettingsScreen`, `Menu`, `Choice`, `StoryCard` (with data-driven `standing` and `first` rows), `Paper`, `Journal`, `Touch` (any action may declare `"when"` / `action_available()` to hide its button when unavailable), `Presenting`, `Spots`, `Marks`, `LessonCard`, `Legend`, HUD and subtitles, laid out in points (see below) |
| `saves.gd` | Versioned saves (`FORMAT_VERSION = 2`) over `interface/keep.gd`, numbered migration steps (`register_step(to_version, fn)` and `register_legacy(source)` for strictly read-only legacy imports without mutating old files), partial/junk save recovery via `like` + sanitization, mechanic snapshots, and refusing saves mid-conversation or mid-action |
| `mechanics/mechanic.gd` | Base contract for thin mechanic adapters (`setup`, `keys`, `shared_key_states`, `steps`, `ask`, `perform`, `on_action`, `action_available`, `action_calls`, `action_shows`, `goal_mark`, `sync_spots`, `step`, `has_player`, `input_state`, `player_*`, `camera_mode`, `camera_state`, `can_save`, `snapshot`, `restore`, `let_go`, `dispose`) |
| `mechanics/{climb,drive,horse,fight,stealth}.gd` | Thin built-in adapters loaded lazily ONLY when named in `manifest.json` / `place.json` `"mechanics"`. A game naming none loads zero extra files and runs identically. `tools/play/engine.py` reads `"mechanics"` so exports keep only declared adapters and their modules |

## Smallest game

```gdscript
extends "res://addons/anka_world/story/story_game.gd"
```

Put your JSON files (`manifest.json`, `place.json`, `people.json`, `missions.json`, `dialogues.json`, `choices.json`, `regard.json`, `schedules.json`, `words/*.json`) in `res://data/` and attach that one-line script to the root `Node3D` of `main.tscn`. Or add `StoryGame.new()` as a child and set `data_dir` / `saves` before `add_child()`.

## Data keys

All game-specific names, places, languages, tasks, wait spots, notices and dynamic card values live in JSON, checked statically by `tools/story/check.py`:

| File | Keys |
| --- | --- |
| `manifest.json` | `root`, `hours_per_day`, `languages`, `language_names` (`{code: label}`), `mechanics` (`{"climb": true, "drive": true, "horse": true, "fight": true, "stealth": true}` or list), `placeholders` (extra `Loc` variables), `title`, `subtitle`, `end_title`, `credits` (`[{"head", "text"}]`), `moods` / `acts` (optional extra moods/gestures), `saving_messages`, `files` (`stops`, `dialogues`, `choices`, `place`, `people`, `regard`, `schedules`, `texts`) |
| `missions.json` | `stops` (each with `id`, `name`, `note`, `when`, `open`, `beats`, `steps`; steps also support mechanic kinds `climb`, `rope`, `drive`, `park`, `stop_at`, `ride_horse`/`horse`, `fight`, `fight_lesson`, `stealth`/`sneak`, `action` for goal mark button, `way`/`via` waypoints, and `win`/`lose` results; `drive` also exposes `pulled_over` and `cruising` conditions and `pull_over` / `cruise_up` / `cruise_down` keys), `lessons` (each may have `fingers`, the tip for somebody who plays with fingers), and `notices` (`[{"id"?, "fact" | "when", "text"}]` — one-shot HUD notices triggered by a fact or condition, persisted in saves). Beat `card` `data` supports `"ends": true` and dynamic `rows` values: `{"standing": "<cast_id>", "prefix"?: "standing."}` and `{"first": [[cond_list, text_key], ...], "else"?: text_key}` |
| `dialogues.json` | `scene_id -> [{"who", "text", "place"?, "to"?, "time"?, "mood"?, "act"?}]`. `mood` drives `people/face.gd` (`neutral`, `smile`, `grin`, `angry`, `worried`, `surprised`, `hurt`, `tired`, `smug`); `act` drives `people/gestures.gd` (`wave`, `nod`, `shrug`, `point`, etc.) and ends cleanly on hurry, skip or abort |
| `choices.json` | `choice_id -> {"over", "ask", "note"?, "seconds"?, "otherwise"?, "late"?, "leave"?, "way_out"?, "first"?, "options": [{"id", "text", "note"?, "shut"?, "then": [...]}]}`. As many options as it needs, at least two, or one beside a `way_out`. `way_out` is a row that is none of the answers: words, or `{"text", "note"?, "then"?}`. Whoever takes it finds the question again at the `mark` of the step, by the button that the step names in `label`. Leave at least one answer open, unless there is a way out. Any `first` and `leave` must be open, and positive `seconds` requires an open `otherwise`, or `""`: then nobody answers, the results in `late` happen, and the question waits like one that was left. |
| `place.json` | `latitude`, `declination`, `aerosol_depth`, `hour`, `indoor` (default `false`; only indoor places or floors with `"indoor": true` assume a 2.35 m default camera ceiling), `acoustics`, `sound_bank`, `start` (`{at, yaw}`), `floors`, `blocks`, `places` (`{id: {at, yaw}}`), optional mechanic rows (`climbs`, `vehicles`, `horses`, `fights`, `stealth`), optional `wait` (`{"place", "label", "radius"?}` for waiting out closed opening hours), optional `map` (`{"credit"?, "zoom"?, "day"?, "ground"?, "pins": [{"id", "place"|"at", "letter", "says", "note"?, "colour"?, "when"?}]}` for the journal map) |
| `people.json` | `library` (path to a `People` pack or `""` for `StandIn`), `version` (default `"game"`), `player`, `cast` (`id -> {name, note?, knows?, when?, known_at_start?, standing_prefix?, height?, eye?, body?, hair?, top?, legs?, shoes?}`) |
| `regard.json` / `schedules.json` | Passed directly to `regard/regard.gd` and `regard/schedule.gd` |

## Where a game puts its own

Override any hook on a subclass of `StoryGame` (or pass callbacks / call registration helpers when adding `StoryGame` as a child):

| Extension point | Purpose |
| --- | --- |
| `load_data()` | Load tables from another path or in memory |
| `build_place()`, `ground_height_at(at)`, `place_point(id)`, `place_frame(id)` | Supply a real place (mapped town, terrain, rooms, custom sun/sky) instead of `place.json` boxes |
| `build_player()`, `reset_player(at, yaw)`, `step_player(dt)`, `player_position()`, `player_eyes()`, `player_velocity()`, `player_yaw()`, `player_subject()`, `player_seated()`, `snapshot_player()`, `restore_player(data)` | Replace the walking player with a driver, rider or custom controller |
| `build_people()` / `set_people_library(lib)` | Supply a custom `People` character library |
| `build_camera()`, `step_camera(dt)`, `build_audio()` | Custom camera rig/modes or audio setup |
| `register_steps()` / `register_step(key, fn)` | Register game-specific `StepHost` step kinds or `stop/step` handlers |
| `build_mechanics()` / `register_mechanic(name, adapter)` | Register custom game mechanics following `story/mechanics/mechanic.gd` alongside data-declared built-ins; `claim_player()` / `release_player()` guarantee single ownership and clean recovery on scene, reset, load, fall, or freed mount |
| `action_available(action)` | Hide any touch button dynamically when its action cannot do anything |
| `ask_extra(words)` / `on_ask`, `perform_extra(words)` / `on_perform` | Game-specific `line.gd` conditions and results |
| `before_ui()` | Set `Look.*` colours, fonts or fallback scripts before UI creation |
| `extra_keys()`, `on_action(action)` | Add game keys/touch buttons and handle presses |
| `extra_settings()`, `extra_menu_pages()`, `customize_menu(pages)`, `on_menu_action(page, id)` | Extra settings rows and menu pages |
| `map_config()` | Supply `journal.map` (`ground`, `at`, `pins`, `credit`) from a real town or terrain |
| `can_save()`, `save_extra()`, `restore_extra(data)`, `upgrade_save(from_version, data)` | Extra save state, version upgrades and save guards |
| `step_extra(dt)` / `world_stepped(dt)` | Per-frame game hook |

## What lies over the game

Everything that `screens.gd` puts over the world is measured in points of `Screen.point()`, so it has one size on a laptop, a Mac with a Retina screen and a phone with three pixels a point,
and the clock, the notices, the keys, the tip and the marks follow the player's size of letters on top (`Look.text_scale`). Subtitles follow their own size from the settings.

Each picture it is laid out again, in this order: the buttons of the fingers for the state; the hour at the top left, or where a left hand leaves room; the strip of a new mission below both
(`story_card.gd` `keep_clear`); the tip under the buttons, at the right of a wide window and in the middle of a narrow one, and not while the strip is there; the keys at the bottom; the notice near
a fifth from the top; the marks around all of that. Each goes to the nearest place that is inside what the notch and the bar of the system leave (`safe_area(room)`, 12 points in) and touches
nothing before it. Where a very small window has no room for a notice beside the strip, the notice waits and its time with it, and a tip makes way for a notice. The keys break into rows of one
where they are wider than the window. Subtitles stand at the bottom of the picture, above the bar of a film if there is one, and above the buttons of the fingers or between them where that leaves a line of 360 points (`subtitle_area(room)`), in a box as wide as their
words. `laid_out()` gives all of it as `[name, Rect2, can be pressed]`, for a check.

`starter/story` draws itself with `-- --capture FOLDER [--touch | --pad] [--scale 2] [--lang vi] [--notch 47,0,47,21] [--only 07,12]`, which shows a window of another density, hand or notch on any machine.

## Cost and limits

- Measured headless in Godot 4.7.2 on Linux (4 turns of 300 walk frames and 120 talk frames on the sample story, shared machine):
  - Before (788-line `starter/story/game/main.gd`, unstepped cinema actors): walk `1,165–1,179 µs/frame`, talk `576–640 µs/frame`.
  - After (`addons/anka_world/story/` with live `Touch`, `Journal`, `Face` + `Gestures` actor stepping): walk `1,274–1,424 µs/frame` (+100–245 µs), talk `1,013–1,214 µs/frame` (+437–574 µs because cinema speakers now animate face moods, speech and gestures every frame instead of standing still).
- `screens.gd` takes from the game's own `cfg`: `journal_moves` (the moves of the journal), `queue` (a story's own queue instead of `line`) and `present_more` (what presenting.gd waits for, and the signals that tell it). The cards
  in `then` of a beat's card have their rows filled like the first.
- Uses `Cinema.talk()` for dialogue scenes; multi-camera authored cutscenes should be supplied by a custom `present_ways` handler or `staging/cinema.gd` directly.
- Saves refuse to write while `cinema.playing()` is true so a player is never stranded mid-conversation; autosaves happen cleanly at spot/choice boundaries. A slot without campaign data (`line`) or whose player position is not three finite numbers is refused without disturbing a live game; corrupt auxiliary fields inside a valid v2 save (bad clock, non-finite yaw, broken schedule/extra) are replaced with safe defaults while preserving valid campaign and regard progress.
- Verified by `tests/anka_story_host.gd` (second unlike story: winter relay station, French/German, 3 people, 3 missions with a losable step, no opening hours, custom rover player, custom `calibrate` step kind, mood/act, journal, touch, save versioning/junk/mid-conversation guards) and `tests/starter.py`. `-- --shapes` runs only `_test_every_shape`: six shapes of window, from a television to 195 by 422 points, each at one, two and three pixels a point, in French and German, with fingers and keys, and once with letters at 150 %: nothing outside what the notch leaves, nothing over anything that can be pressed, no letters under 11 points or cut off, buttons of 44 points, subtitles inside their box and clear of the buttons, the speaker in the picture. The half second in which `camera/view.gd` hands the picture to a talk is not judged, and counted.
- `-- --shapes upright` runs one shape. All 42 windows take about 20 s when the machine is free.
- Cost of `step_world`, headless on a machine with a load of 30, in turns, 400 pictures each: with keys 3.0 to 3.9 ms before and 1.6 to 4.5 ms after, with fingers 1.6 to 4.7 ms before and 1.7 to 3.7 ms after. That is noise. A place is searched for only when something moved: without that, fingers cost about 1 ms more.
