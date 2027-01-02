# interface

What a game needs between its world and the player. The starter uses all of it: copy from there.

| File | Does |
| --- | --- |
| `keys.gd` | One list of what every key, mouse button, gamepad button, trigger and stick does, with live rebinding and last-used-device caps. The game asks it `pressed`, `released`, `held`, `strength` and `way`, and hints, legends, lesson cards, marks and spots draw caps from the same rows. Two things on one input in overlapping states are an error at the start. `code(event)` is the key itself, also in a browser, which calls Shift and 4 "$" |
| `legend.gd` | Rows of keys and what they do as one panel. `show_rows([[["E", "Order"]], [["WASD", "Walk"]]])`. Set `columns` to minimum widths for a table, including inter-column gaps. Use `PackedFloat32Array([0])` to fit any number of columns to their contents. Only a change of rows measures the items. Long labels can make the panel wider than the window, so check `size` after `show_rows` and scale it to fit. `text` holds the same words for checks |
| `marks.gd` | Marks over things that can be used. `show_marks(camera, [{"at": point, "key": "E", "label": "Order", "near": 1.0}])`. Below 1 a mark is a dot that fades with distance. Single-character caps stay circular; wider mouse or gamepad caps widen into a rounded pill and expand `plate_of()`. Set `edges = true` to keep off-screen or behind-camera goals at the screen edge with `←`/`→` arrows (holding their side across a two-degree dead band straight behind so they do not flicker) and vertical clamping when looking down or up while ahead; order is preserved. Set `taken` to screen-space `Rect2`s of panels to stay clear of via `plate_of()` and `Marks.beside(one, others, room)`. Leaving `edges = false` and `taken = []` keeps the original on-screen-only behaviour |
| `spots.gd` | What can be done where the player stands: one key, one label, one thing at a time. `offer(id, at, radius, label, does, vars, more)` accepts a `Vector3` or a `Node3D` (followed live, pruned if freed), `more.car` (`"no"`, `"only"`, `"also"`), `more.first` for priority and optional `more.action` for the prompt action id. `near(at, seated)`, `hint(at, seated, cap_of, action)` (merges `"cap"` from e.g. `keys.cap`), `use(at, seated)`, `drop(id)`, `clear(prefix)` |
| `loc.gd` | Languages as data, with live `changed(lang)` signal. Pass config: `languages`, `tables` (path template with `%s`, folder of `<lang>.json`, or Dictionary), `variables`, `money`, `grouping` (per-language separator string or `{separator, size}` / `{separator, first, rest}`), `caps` (such as `{"[E]": "use"}`), `default_name`, `name_pattern` (tested on `value.to_lower()`), and `saving` (mapping `keep.gd` trouble strings to table keys). `t()`, `pick()`, `format_number()`, `set_language()`, `valid_name()`, `set_player_name()`, `saving()`. Tokens are resolved in one pass over the template only, so inserted text and missing variables never become key bindings |
| `dial.gd` | A small panel for the time of day and the rain, over `lighting/clock.gd` |
| `photo.gd` | Photographs without the panels, into the player's pictures, written on another thread. In a browser each is a download |
| `shutter.gd` | One clean frame of this viewport. Hides overlays for the exposure and puts them back even if the renderer stops |
| `prints.gd` | A local album for each save. Keeps one picture per stamp and the most recent loose photographs |
| `keep.gd` | Saved games: read back before they replace the last one, which stays in reserve. One from a newer version, or that cannot be opened, is never touched. An old one goes through your `upgrade`, and what it lacks comes from `like`, the second argument of `read`. `refuse(slot, why)` keeps a game safe that you cannot use today. `all(slots)` gives every one that can be read, the newest first, and `foreign` reads the files of before |
| `away.gd` | In a browser: tells the game that its page is out of sight, so that it saves and pauses, and turns off the sound meanwhile |
| `curtain.gd` | Dark for a moment, while something jumps |

The game decides what is near, what is allowed and which words to use, in the player's language. No mark is hidden behind a wall, so leave out what the player cannot see.
Key caps show what is printed on the player's keyboard, or the connected gamepad's family when a gamepad was last used. A save holds plain values only, never objects: it is somebody else's file.

## Gamepad, mouse and rebinding

`keys.gd` adds optional fields to each row while keeping every existing row and caller unchanged:

- `mouse`: array of `MouseButton` ints (e.g. `[MOUSE_BUTTON_LEFT]`, `[MOUSE_BUTTON_WHEEL_UP]`).
- `pad`: array of `JoyButton` ints (or 4 D-pad buttons `[up, left, down, right]` for `way()`).
- `triggers`: array of `JoyAxis` trigger ints (`[JOY_AXIS_TRIGGER_LEFT]`, `[JOY_AXIS_TRIGGER_RIGHT]`).
- `axes`: array of `[JoyAxis, dir]` pairs (e.g. `[[JOY_AXIS_LEFT_Y, -1]]`) for directional axis bindings.
- `stick`: `"left"`, `"right"`, or `[axis_x, axis_y]` for analogue 2D `way()`.
- `shows_pad`: optional gamepad cap override while the pad side is at default (`shows` does the same for keyboard/mouse; rebinding clears the stale custom cap until reset).
- `locked`: `true` prevents `rebind()`, swaps and `restore()` from changing or displacing the row.
- `deadzone`: optional per-row radial stick dead zone (default `stick_deadzone := 0.2`).

### Queries, sticks, triggers and hot-plug

- Feed events via `notice(event)` (or directly through `pressed(event, state)` / `released(event, state)`, which are idempotent when called on the same event).
- `way(id, state)` applies a radial dead zone with smooth rescaling from `[deadzone, 1]` to `[0, 1]` and clamps diagonal stick and D-pad length to `1.0` (no speed gain on diagonals). Four-key keyboard rows keep `[-1..1]` per axis (`Vector2(1, 1)` on `W + D`) for existing callers and driving controls.
- Triggers and bound directional axes use hysteresis (`trigger_on := 0.5`, `trigger_off := 0.3`) so holding near the threshold never chatters. `strength(id, state)` returns continuous `[0, 1]`.
- Multiple pads work side by side; releasing one pad while another holds the same action keeps `held()` true and suppresses premature `released()`. `Keys` subscribes to `Input.joy_connection_changed` via a weak static registry (no leak on teardown); unplugging a pad immediately clears all of its held buttons, triggers and sticks, and falls back to `"keyboard"` if no pad remains.
- Active device (`device` `"keyboard"` or `"pad"`, `using_pad()`, `pad_family`, `changed` signal) ignores stick drift below `pad_switch_threshold` (`0.5`) and mouse jitter whose net displacement stays below `mouse_switch_px` (`48.0` px).
- `Keys.detect_family(name, guid)` maps Xbox, PlayStation, Nintendo and generic controllers from Godot's joypad name (including Chrome/Firefox/Safari Web Gamepad API IDs) and SDL2/3 GUID USB vendor bytes (`5e04`, `4c05`, `7e05`). Caps are pure ASCII text (`Cross`, `Circle`, `Square`, `Triangle`, `LT`/`L2`/`ZL`, `View`/`Share`/`-`, etc.) — no trademarked icon files, and every glyph exists in `Look` and fallback fonts.
- `cap(id, for_device := "")` returns `""` quietly for unknown IDs so `keys.cap` can be passed straight to `Legend`, `LessonCard`, `Spots.hint()` and `Loc`. Pass `"key"`, `"pad"`, a family name, or `"key:N"`/`"pad:N"` for a settings screen.

### Rebinding and persistence

- `conflicts(id, slot, event)` reports clashes under the existing `in` and `shift` rules (keyboard `shift` separates key/mouse rows, never pad rows).
- `rebind(id, slot, event, on_clash := "refuse")` supports `"refuse"`, `"swap"` (refused if swapping would create a secondary clash or touch a locked/reserved row) and `"take"` (clears displaced binding, but never one of four walking keys: offer `"swap"` there). `slot` is `"key"`, `"pad"`, `"key:N"`, `"pad:N"`, or an integer index `N` (4-way rows require an indexed slot). Passing `event == null` unbinds the slot.
- Each direction in a four-key or four-button row needs a replacement of the same type. If new actions conflict with a saved layout, restore can drop conflicting overrides to keep movement available.
- `reserved` (default `[KEY_ESCAPE]`) names keys or tokens (`"key:N"`, `"mouse:N"`, `"pad:N"`, `"axis:N+"`) that `rebind()` and `restore()` refuse.
- `reset(id, slot := "")` restores one row (resolving clashes cleanly), `reset_all()` restores all rows, `is_changed(id := "")` checks whether defaults were modified, and `groups()` lists headings in order.
- `changes()` returns a sparse plain-data `Dictionary` of modified sides only, stored by physical keycode so an AZERTY/QWERTZ keyboard stays right and JSON/Keep round-trips losslessly. `restore(data)` ignores removed rows, keeps new defaults on untouched sides, drops malformed/reserved entries, and guarantees `clashes().is_empty()` even when newly added rows collide with an older save.
- `listen(id, slot, opts)` / `capture(event)` / `listening()` / `cancel_listen()` provide the press-to-bind flow with cancel (default `KEY_ESCAPE`), ignoring releases, echoes, mouse motion and stick drift, and reporting `"wrong_slot"`, `"reserved"`, `"clash"`, `"bound"` or `"cancelled"`.

### Why `InputMap` does not back `Keys`

`Keys` deliberately reads Godot's `InputEvent*` types and `Input.is_physical_key_pressed` / `Input.is_mouse_button_pressed` / `Input.is_joy_button_pressed` / `Input.get_joy_axis` / `Input.get_connected_joypads` / `Input.joy_connection_changed` (backed by Godot's SDL GameControllerDB on desktop and the W3C Gamepad API in web exports) rather than `InputMap`:

1. `Keys` rows are scoped by game `in` states and optional three-state `shift` (required, forbidden, or ignored so holding Shift to run does not disturb `F`); `InputMap` is a flat global action list with no state scoping.
2. `Keys` is a `RefCounted` value object with no autoload or global singleton state; multiple independent `Keys` instances (games, sub-screens, tests) never collide in `InputMap`.
3. `InputMap` applies a single axial dead zone per action with no radial stick normalization and no trigger hysteresis.
4. Browser character-key normalization (`?`, `$` when `physical_keycode` is missing or shifted) runs directly in `Keys` without patching `InputMap`.

### Open-source input remappers considered

- **G.U.I.D.E** (`godotneers/G.U.I.D.E`, MIT License): comprehensive context/modifier/remapping framework, not adopted because it requires an autoload, an editor plugin and `.tres` Resource graphs (breaking `addons/anka_world`'s no-autoload / no-editor-plugin / plain-data-save rules). We took its key edge cases: per-device slot filters during capture, explicit clash reporting, and schema validation when loading older remaps.
- **Official Godot `gui/input_mapping` demo** (`godotengine/godot-demo-projects`, MIT License): mutates the global `InputMap` directly with no state/shift rules, no radial stick dead zone, no trigger hysteresis and no pad-family caps.

### Cost, limits and testing

- Per-event and per-frame work is linear in the number of rows (`O(rows × connected_pads)`, typically < 50 rows and 1–4 pads). `tests/anka_keys.gd` covers two invented games (Harbour Courier and Alpine Observatory) with synthetic events.
- **Limit**: no physical gamepad hardware was attached when building this module; desktop SDL mappings and browser Gamepad API mappings were verified through Godot's API contracts and synthetic `InputEvent*` events only, and still need a smoke check on real Xbox, PlayStation and Nintendo controllers (and a real browser export).

## Local photographs

Godot already has viewport readback and a JPEG encoder. Use these with `Keep` when pictures belong in the game. A browser stores them with the other files under `user://` in IndexedDB. Clearing the site's data removes them. They never need a download, an account or access to the player's pictures folder.

```gdscript
var camera := Shutter.new()
var album := Prints.new("user://hike", 24)

func setup():
    add_child(camera)
    camera.taken.connect(keep_picture)

func shoot():
    if not camera.take([hud, finder]): say("Camera unavailable")

func keep_picture(frame: Image):
    if not album.add(frame, {"stamp": "gate", "title": "East Gate"}): return
    var i := album.pages.size() - 1
    title.text = album.pages[i].title
    print_view.texture = ImageTexture.create_from_image(album.image(i))
```

Only call `take` when the world is in view. It returns false when busy, outside the tree or headless. While in the tree it reports one image, or null after two idle frames without a draw. Leaving the tree cancels the shot. A stamp is an optional stable string ID. Pick a capacity with room for every stamp and any extra shots. At capacity the oldest unstamped picture makes way. `add` returns false for a duplicate stamp, a full book of stamps, an empty image or a failed write. `image(i)` returns null if that page has gone or is unreadable.

Each of the 32 slots by default stores one JPEG up to 960 × 540 and 96 KiB, plus up to 240 characters each of title, caption, stamp, date and clock. The active JPEGs use at most 3 MiB. Each slot can have one reserve, with a temporary or damaged file during recovery. Pictures stay outside normal autosaves. Opening reads and checks one slot at a time and retains only the text and page order. Decode just the page on display. Capturing reads a full frame and compresses on the main thread, so use it for stills. `tests/anka_prints.gd -- FOLDER` exercises a survey and portraits. `tests/anka_shutter.gd` checks capture and cancellation. Run the latter with a display to check pixels, or add `--disable-render-loop -- --dark` to test the timeout.

## Panels

A bar with the hour and how one is, round buttons, what comes next, a map that turns, a card about the place, and the speed. Each is a `Control` that is handed plain values as often as you
like and draws only when they have changed. None knows a place, a stage or a file of the game. Sizes are points at 1280 by 720: put them into one `Control` and scale that.

| File | Is handed |
| --- | --- |
| `look.gd` | One look for all: colours, fonts (Barlow, Barlow Condensed and Inter with Vietnamese and Latin-extended fallbacks) and icons, which are paths of an SVG. Change `Look.accent` and the others, add to `Look.icons`, or call `Look.add_fallback(font)` for other scripts before you make the panels |
| `gauges.gd` | `show_state("8:06 AM", [["food", 0.77], ["battery", 0.4]], "$50.00")` |
| `tools.gd` | `show_tools([{"id": "auto", "icon": "wheel", "label": "Autopilot", "key": "G", "on": false}])`. Tells `pressed(id)`. Let a button call what its key calls |
| `cue.gd` | `show_cue("right", "300 ft", "Harbour Street", "Coast road")`. Without an icon it hides |
| `pace.gd` | `show_pace(45, "mph", "D", 0.3, "Electric estate")`. A sixth value marks the speed that the car holds, as a share like the fourth |
| `chart.gd` | `show_ground` once: route, water, sand, parks, houses, streets, in metres as x and z. `show_place(at, yaw, along, title, state, below, clock)` every frame, the last for the time of day in the lower right corner. `pins`, `head_for`, `day`, `zoom_by`. `show_route(line)` changes the way and leaves the ground as it was made. `Chart.lanes(net)` makes the streets out of a town's network. The ground is one mesh for each colour, so 2,700 houses cost as much as ten, and nothing is fetched while one plays |
| `tuck.gd` | Any of these, or a panel of your own: `add("map", chart, "Map", SIDE_LEFT)` once and `lay(area, dt)` after you have placed them. A small button puts a panel away to a tab on that edge, a press on the tab fetches it. `away()` is for the save, `put(names)` from it. The panel keeps its own `visible` and `modulate` and lies beside the screen while it is away. One that is hidden for another reason has neither |
| `titles.gd` | `show_title({"kicker", "title", "body", "grand"}, 0, 3, 0.4)`: a film's title over the picture, with bars, how many follow and a button to leave. The game moves its camera by the same number |
| `card.gd` | `show_card({"kicker", "title", "story", "photo", "credit", "focus"}, "3 / 12 visited")`. Tells `asked("next")` and `asked("back")`. The player folds it to a tab |
| `lesson_card.gd` | A small optional key card (`292` pt wide) that wraps text and emits `dismissed` on click. `present(row, full, cap, fallback_key := "Look", hide_label := "Hide tips")` redraws only when text, key cap or dismiss text changes; `fits()` checks every wrapped line and header against the card width |

`tests/anka_panels.gd -- FOLDER` draws all of them for two invented places. `tests/anka_story_shell.gd` checks `spots.gd`, `marks.gd`, `loc.gd`, `lesson_card.gd` and Vietnamese/Latin-extended glyph coverage in `look.gd` across two invented settings. Whoever shows map data writes its credit beside the map: OpenStreetMap asks for it.

### Fonts and other scripts

The fonts are Barlow, Barlow Condensed and Inter under the SIL Open Font License 1.1: each family lies beside its `LICENSE`, and `fonts/CREDITS.md` records maker, source address, date, licence and SHA-256 of every cut. `tools/play/package_mac.py` puts both into the notices. They are resources made by `tools/fonts.gd`, so that they need no import and a fresh checkout runs at once.

Each of the five Latin base faces (`TITLE`, `STORY`, `LOGO`, `NUMBER`, `PLAIN`) attaches its Vietnamese and Latin-extended cuts from the same family as fallbacks at load time (193,984 bytes added across ten `.res` files), and `Look.inter(weight)` applies the requested `wght` variation to Inter's Vietnamese and Latin-extended fallbacks as well. Latin text hits the base face first and renders unchanged.

For another script (Japanese, Arabic, Korean, Devanagari, and so on), load your own `FontFile` and call `Look.add_fallback(font)` once at startup: it appends the fallback to all five base faces and to every cached or future `Look.inter(weight)` face. `marks.gd` still draws with `ThemeDB.fallback_font`.

### Story shell cost and limits

- `spots.gd`: linear scan over active rows on `near()` / `use()` in the XZ plane (`FLAT`); vertical distance is ignored, so stacked floors need separate spot sets or caller filtering.
- `marks.gd`: `beside()` checks `O(N^2)` candidate corners against `taken` plus earlier marks; fine for a handful of HUD panels and a few goal marks, not for dozens of marks at once. If no free spot fits inside the viewport, `beside()` keeps the clamped starting point.
- `loc.gd`: loads every configured JSON table once at `_init()`. Token rendering scans the template string once with a single compiled `RegEx`; nested placeholders inside substituted values are never expanded. `name_pattern` is matched against `value.to_lower()`, and `format_number()` formats integers only.
- `lesson_card.gd`: fixed width (`292` pt), splits on ASCII spaces (`split(" ", false)`), and skips redraw when text, key cap and dismiss text are unchanged. Scripts without spaces between words need explicit line breaks or a custom wrapper.

### Water on the chart

Use `Chart.water(land.heights, land.water, 2)` for the `water` entry in
`show_ground` when opening a place. The input is a decoded, finite Heights grid.
You can set a different elevation for a lake. A level of `-INF` leaves it dry.
It reads every second sample in this example and always keeps the last column and
row. At full detail omit the third argument.

The chart interpolates water crossings along each sampled row. Where the number
of channels changes, each row covers half of the interval. An island narrower
than the sample spacing can disappear. This is a map layer, unsuitable for
physics and navigation. Keep using the actual land for both. Sampling costs
one pass over the chosen rows and columns. Memory scales with the number of
wet spans, drawn as one mesh. Generate once at arrival and let the chart
rotate it. The caller supplies decks, beaches, walks, buildings and labels.
