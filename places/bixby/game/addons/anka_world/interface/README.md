# interface

What a game needs between its world and the player. The starter uses all of it: copy from there.

| File | Does |
| --- | --- |
| `keys.gd` | One list of what every key, mouse button, gamepad button, trigger and stick does, with live rebinding and last-used-device caps. The game asks it `pressed`, `released`, `held`, `strength` and `way`, and hints, legends, lesson cards, marks and spots draw caps from the same rows. Two things on one input in overlapping states are an error at the start. `code(event)` is the key itself, also in a browser, which calls Shift and 4 "$" |
| `legend.gd` | Rows of keys and what they do as one panel. `show_rows([[["E", "Order"]], [["WASD", "Walk"]]])`. Set `columns` to minimum widths for a table, including inter-column gaps. Use `PackedFloat32Array([0])` to fit any number of columns to their contents. Only a change of rows measures the items. Long labels can make the panel wider than the window, so check `size` after `show_rows` and scale it to fit. `text` holds the same words for checks. Sizes are points: `unit` is pixels of a point (`Screen.point()` times `Look.text_scale` in the story), and `size` and `letters()` are pixels |
| `marks.gd` | Marks over things that can be used. `show_marks(camera, [{"at": point, "key": "E", "label": "Order", "near": 1.0}])`. Below 1 a mark is a dot that fades with distance. Single-character caps stay circular; wider mouse or gamepad caps widen into a rounded pill and expand `plate_of()`. Set `edges = true` to keep off-screen or behind-camera goals at the screen edge with `←`/`→` arrows (holding their side across a two-degree dead band straight behind so they do not flicker) and vertical clamping when looking down or up while ahead; order is preserved. Set `taken` to screen-space `Rect2`s of panels to stay clear of via `plate_of()` and `Marks.beside(one, others, room)`, and `inside` to what a notch leaves. `unit` draws them in points. Leaving `edges = false` and `taken = []` keeps the original on-screen-only behaviour |
| `spots.gd` | What can be done where the player stands: one key, one label, one thing at a time. `offer(id, at, radius, label, does, vars, more)` accepts a `Vector3` or a `Node3D` (followed live, pruned if freed), `more.car` (`"no"`, `"only"`, `"also"`), `more.first` for priority and optional `more.action` for the prompt action id. `near(at, seated)`, `hint(at, seated, cap_of, action)` (merges `"cap"` from e.g. `keys.cap`), `use(at, seated)`, `drop(id)`, `clear(prefix)` |
| `loc.gd` | Languages as data, with live `changed(lang)` signal. Pass config: `languages`, `tables` (path template with `%s`, folder of `<lang>.json`, or Dictionary), `variables`, `money`, `grouping` (per-language separator string or `{separator, size}` / `{separator, first, rest}`), `caps` (such as `{"[E]": "use"}`), `default_name`, `name_pattern` (tested on `value.to_lower()`), and `saving` (mapping `keep.gd` trouble strings to table keys). `t()`, `pick()`, `format_number()`, `set_language()`, `valid_name()`, `set_player_name()`, `saving()`. Tokens are resolved in one pass over the template only, so inserted text and missing variables never become key bindings |
| `dial.gd` | A small panel for the time of day and the rain, over `lighting/clock.gd` |
| `photo.gd` | Photographs without the panels, into the player's pictures, written on another thread. In a browser each is a download |
| `shutter.gd` | One clean frame of this viewport. Hides overlays for the exposure and puts them back even if the renderer stops |
| `prints.gd` | A local album for each save. Keeps one picture per stamp and the most recent loose photographs |
| `keep.gd` | Saved games: read back before they replace the last one, which stays in reserve. One from a newer version, or that cannot be opened, is never touched. An old one goes through numbered migration steps (`add_step(to_version, fn)`, run in ascending order on a deep copy without ever modifying the source file) and/or `upgrade`, and what it lacks comes from `like`, the second argument of `read`. `refuse(slot, why)` keeps a game safe that you cannot use today, `erase(slot)` deletes a slot and its `.old` backup while refusing locked or newer saves, `all(slots)` gives every one that can be read, the newest first, `foreign` reads the files of before, and `Keep.import_legacy(sources)` imports older save prefixes strictly read-only (`tests/anka_save_migrations.gd`). On Web, mirrors verified `ATUMKEEP` bytes and deletion tombstones synchronously into `localStorage` (`atum-keep:`), reconciles each slot on first use, triggers serialized `IDBFS` flushes via `window.atumSyncFS` (from `tools/play/web/pack.mjs`), reports `STORAGE_BLOCKED` when both stores refuse writes, and exposes `sync_status()` |
| `away.gd` | In a browser: tells the game that its page is out of sight, so that it saves and pauses, and turns off the sound meanwhile |
| `curtain.gd` | Dark for a moment, while something jumps |

The game decides what is near, what is allowed and which words to use, in the player's language. No mark is hidden behind a wall, so leave out what the player cannot see.
Key caps show what is printed on the player's keyboard, or the connected gamepad's family when a gamepad was last used. A save holds plain values only, never objects: it is somebody else's file.

On Web, `write` and `erase` succeed when the synchronous mirror accepts the change or a persistent filesystem flush is requested without a known error. Check `sync_status().lastError` for later failures. `synced` tracks completion of requested flushes. Without the packer patch, Godot can request a flush but cannot confirm completion. A reload before the flush finishes can lose a change if the mirror was unavailable. `tick` reports blocked storage once per outage and keeps trying. Use a distinct save prefix for each game on the same origin.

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

## Fingers

`touch.gd` puts the rows of `keys.gd` under the fingers. There is no second table: a row says with `touch` where a thumb finds it. Nothing changes for a game that does not add the node.

```gdscript
keys = Keys.new([
	{"id": "walk", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "stick": "left", "says": "Walk", "in": ["foot"], "touch": "move"},
	{"id": "run", "keys": [KEY_SHIFT], "says": "Run", "in": ["foot"], "touch": "edge"},
	{"id": "look", "keys": [], "stick": "right", "says": "Look", "in": ["foot", "fight"], "touch": "look"},
	{"id": "use", "keys": [KEY_E], "says": "Open, take, talk", "short": "Use", "icon": "hand", "in": ["foot", "fight"], "touch": {"foot": "main", "fight": "far"}},
	{"id": "pause", "keys": [KEY_ESCAPE], "says": "Pause", "short": "", "icon": "pause", "touch": "top"}])

var touch := Touch.new()
layer.add_child(touch)                       # over the game and its panels, under the screens
touch.loc = loc
touch.keys = keys
touch.looked.connect(view.turn_touch)        # camera/view.gd, in points
settings = Settings.new(Settings.standard({"window": get_window(), "loc": loc, "touch": touch}), keys)

func _process(_dt):                          # as often as you like, it draws only what is new
	touch.show_state(state, {"calls": ["use"] if near else [], "away": [] if armed else ["reload"]})

func _unhandled_input(event):                # as before
	match keys.pressed(event, state):
		"use": use()
	if keys.released(event, state) == "bow":
		if Keys.lost(event): lower_bow()     # a call came in: nobody let go
		else: shoot()
```

| `touch` | Where, and what it does |
| --- | --- |
| `move` | The stick, for a row that `way` reads. It appears under the thumb, or waits in one place if the player wants that |
| `edge` | Pushing that stick over its rim, such as running. It begins at 1.16 of the ring and ends at 1.0, so that it does not stumble |
| `look` | Dragging wherever nothing else is. It tells `looked(by)`. A thumb that holds a button turns the view too, once it has moved 12 points |
| `main`, `near`, `far` | The large button, up to three beside it, up to five beyond them. The first rows of the table get the places that are easiest to reach |
| `side` | Up to three over the stick |
| `top` | Up to five along the upper edge, from the corner over the buttons inwards |
| `hold:use`, `twice:use` | Holding (0.42 s) or double tapping the button of `use`. That one then acts when the finger leaves, if it can be held. Of a double tap the first acts at once and the second is the other action |
| `tap`, `twice`, `hold` | The same on the free picture, where no stick would appear. `touch.tapped` is where |

A Dictionary gives a place for each state, an Array several places for one action. `short` is the word on the button, `says` without it, and `""` leaves only the icon. `Touch.faults_in(rows)` says what is wrong
with a table, and `touch.faults(true)` which words do not fit on their button in this language. Both belong in a game's own test.

- **The game does not know that it is a finger.** `pressed`, `released`, `held`, `strength` and `way` answer as for a key, `keys.device` is `"touch"`, and `cap`, `hint`, `Loc`, spots and marks say "Use", "Stick" or "Hold Use". A hint
  leaves out a button that bears the same words. A quick tap stays held for one picture and one step of physics, so that a game that only asks `held` does not miss it.
- **Nothing stays held.** Each finger belongs to what it touched first. A touch that the system cancels, a lost focus, a page that is hidden, a turned or resized window, a screen of `screen.gd`, `show_state("")`, a hidden layer, a key, a
  gamepad and a layer that is removed let go of everything. The end reaches the game as an event too, after the pause if the tree stands still, and `Keys.lost(event)` is true for it. Ask for more with `touch.let_go()`.
- **Another state under the fingers.** The thumb on the stick goes on with the stick of the new state, a button that is still there stays held, and one that is gone lets go.
- **A screen that has just come up.** Whoever fights with a thumb taps five times a second, and the next tap would dismiss a card before anybody saw it. `show_state("card", {"settles": 0.6})` lets taps, holds and the buttons that
  this state brings answer only after so many real seconds. The stick, the view and whatever stood there before go on. `choice.gd` (0.35 s) and `story_card.gd` (0.6 s) do the same for a finger by themselves, see `settles`.
- **The mouse that Godot makes out of the first finger** is no mouse while the node is there: `Input` holds its left button, and without this the thumb on the stick would fire. Screens still get it. Give the rectangles of your own panels
  to `touch.taken`, or their buttons are not reached, and the plates of marks to `touch.prompts = [[rect, "use"]]`. `touch.places()` is what the controls cover, for `marks.taken`.
- **It shows** once a finger is used and goes with the next key, mouse or gamepad. The first finger presses no button, as nobody had seen one yet.
- **Settings**: size, how much shows through, left-handed, a stick that stays in place, and Move buttons, on the page of the controls and only where there is a touch screen.
- **Arranging.** `touch.layout` says where the player has put a slot and how large it is: `{"main": {"x": 0.9, "y": 0.8, "size": 1.2}, "move": {"x": 0.2, "y": 0.75}}`. A slot is a place and its number
  (`main`, `near.1`, `top.0`, `move` for the stick), so a slot stays where it was put in every state. `x` is a share of the width from the side of the stick, so that a left hand gets it mirrored, `y`
  a share of the height, of what the notch leaves. `size` is 0.75 to 1.4 and never brings a button under 44 points or under what its word needs. What the player moved is placed first, the rest where it always stands, and
  anything that would lie outside or over another moves to the nearest free place. The stick then waits at its place. `touch.arrange(done)` opens `touch_arrange.gd` over the screen on top: drag
  with a finger or the mouse, or choose with the keys or a gamepad, press to pick up, move with the arrows or the cross, press again. Minus and plus, the wheel or the shoulders make it smaller or
  larger, Reset goes back to the first arrangement, and Done, Escape and B keep it. `Settings.standard({"touch": touch})` has the button for it and the row `touch_layout` that saves it, as plain
  data through JSON. The temporary screen frees itself on close. Read the saved layout from `touch.layout` or the callback. `Touch.fits_layout(value)` cleans what a save brings. A window so small that the usual places touch is settled the same way: the stick and the large button stay, then `near`, `far`, `side` and `top`, whatever the order of the table.
- **Look.** Plates, ink and accent come from `look.gd`. However much the player lets through, the words keep a contrast of 4.5 on white and on black, as `Touch.least_solid` works it out from the colours. Targets are 46 points or more, letters 12, and
  18 at 150 %. A word that is too long does without its icon, then takes two lines, then shrinks to no less than 11.

**Cost.** Four nodes. Everything but the letters is one picture, drawn in one go. In English three to five buttons and the stick add 2 or 3 draw calls. In Vietnamese, whose letters come from two font files in turn, seven buttons add 8 or 9 and a
fight with thirteen adds 20 (OpenGL in software on Linux, 2D only). Walking and looking draw nothing again, and a press and its end draw once each. Time was measured headless on a computer with twelve threads that other builds were filling,
in two games and four runs of seven rounds, so most of the spread is theirs: a picture in which nothing happens 2 to 86 µs, mostly 2 to 5. One with a thumb on the stick 9 to 298, mostly 11 to 18. Another state 0.2 to 3.8 ms, mostly 0.25 to
0.9. Painting for another size, colour or share of see-through 11 to 87 ms, which happens at the start, after a turn and in the settings.

**Limits.**

- No real phone and no real thumb has tried it, in no browser either. All of it was checked with synthetic touches, and the pictures were drawn on a computer.
- The player can move and resize buttons but not the stick's size. There is no second stick for looking, no vibration, no help with aiming and no sheet with more buttons. More than nine buttons for the thumb and three over the stick do not fit: use a wheel or a page of your own.
- A page from `tools/play/web` that stays landscape lays itself over the game when the phone is upright. The window does not change then, so call `touch.let_go()` from `window.atumUpright` if the game goes on behind it.
- Words are placed from left to right. Nobody has looked at it with a right-to-left script, and a screen reader is told nothing.

**Considered.** `InputEventScreenTouch` and `InputEventScreenDrag` are what it is built on: they have the number of the finger and say when the system cancelled it. Godot's
[`TouchScreenButton`](https://docs.godotengine.org/en/stable/classes/class_touchscreenbutton.html) and the `VirtualJoystick` of 4.7 were compared by their properties and not built in. Both press actions of the global `InputMap`, which
`keys.gd` does without (see above), so a game would need that second table. The button is a `Node2D` with a picture of its own for each, without words, holding, a place in a safe area or a way to tell a cancelled touch. The joystick has
the same three ways to stand, and knows nothing of the buttons that it must not cover or of running at its rim. Start from it if a game needs only a stick and uses `InputMap`.

`tests/anka_touch.gd` plays two invented games with nothing but touches, a beach by day and a rider at night in Vietnamese with letters at 150 %, left-handed. `arranged` crowds every slot onto one spot at
five sizes with both hands, saves through JSON, resets, and moves buttons on the screen of arranging by mouse, keys and gamepad. `-- --pictures FOLDER` with a display draws every state at five sizes.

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

## Screens of a story

Questions in a talk, cards, papers, the menu and the settings: one family on one base, in the game's own colours and type. They show data and send signals. What a choice means, what a save holds and what is paid stays with the game.

| File | Is handed |
| --- | --- |
| `choice.gd` | `ask({"over", "ask", "note", "options": [{"id", "text", "note", "shut", "picture"}], "way_out", "seconds", "otherwise", "leave", "first", "vars"})`. As many answers as it needs, in a list that scrolls under the question. `way_out` is a row that is none of them, always in sight below the list, which Escape and B take. Without it and without `leave` there is no leaving. `otherwise` is the answer that time gives, or `""` for none. Tells `chosen(id, by)`, where `by` is `player`, `time` or `left` and `id` is `""` for no answer, `second_left(n)`, and `refused(id)` for one that is shut. Or wait for it: `var told = await choice.ask_for(question)` gives `{"id", "i", "by", "left"}`, with `by` `shut` when the game closed it and `fault` when it could not be asked. `Choice.fault(question)` says what is wrong with one, for a check that reads a whole story. Numbers for the keys are left out after a finger (`fingers()`, which also asks `keys.device`), and from the tenth answer on |
| `story_card.gd` | `show_card({"kicker", "title", "note", "accent", "rows": [[name, value]], "picture", "gains": [{"says", "icon", "vars"}], "go_on", "vars", "short", "seconds", "grand", "passes", "least", "then"})`. Tells `entered(card)` and `dismissed(card)`. Held, it stops the world and waits. `passes`, true or seconds, lets a full card go by itself, never sooner than it can be read, and [held](#time-that-runs) by a button, an arrow, the wheel or a tap. `least` are the first seconds, up to ten, in which it cannot be pressed away. `then` is the card that follows it before anybody else's, an Array of them or a Callable. `busy()` is true until the last has gone. `short` is a strip at the top that takes neither keys nor time, and goes below whatever of `keep_clear` (Rect2 in pixels, such as the buttons of `touch.gd`) lies in its way. `strip()` is where it lies. `grand` fills the screen |
| `paper.gd` | `hold({"id", "title", "about", "thought", "vars", "at_once", "pages": [{"picture", "text", ...}]})`. Tells `opened(id)`, `turned(page)`, `arrived(n)` and `put_away(id)`. A page with a `picture` shows it, one without is a sheet of `leaf.gd`. The lines of a chat come one after another, and `add(line)` brings one that is written meanwhile. Zoom up to fourfold, and always the same words in plain type |
| `leaf.gd` | One sheet drawn from data: `heading`, `stamp`, `badge`, `image`, `rows`, `fields`, `table`, `chat`, `text`, `sign`, and how it looks. `leaf.write(page, vars)`. A `Control` of its own, so the sheet that is held up can also lie on a desk of the world in a `SubViewport` |
| `presenting.gd` | `Presenting.new(line, {"card": card.present, "paper": paper.present, "scene": func(entry, done): ...})` shows the queue of [`journey/line.gd`](../journey/README.md) one after the other, and finishes each token once. Or any queue with `presentation()` and `finish(token)`, or two functions. A way to show something may be `{"show", "while", "after"}`: it is over when `while` says false. `{"waits": ..., "told": [signals]}` comes third. Call `cancel()` before shutting the old screens and `go_on(true)` after restoring the queue. Let go of it with `dispose()` |
| `menu.gd` | `menu.pages.pause = {"rows": ["resume", "save", "load", "settings", {"id": "to_title", "loses": unsaved}]}` and `menu.open("pause")`. Pages are rows, save slots of a `keep.gd`, credits, a `make` of the game's own or another `screen`. A row may hold a value: `write` a name that is checked, `pick` one of several with colours or pictures. A page may have a `figure` beside it, and the first page a `compose`. Tells `picked(page, id)`, `changed(id, value)`, `lit(page, id)` and `turned(by)`. It neither loads nor saves |
| `journal.gd` | The book of a story: missions, people, papers, a map and lessons. See [below](#the-journal) |
| `long_list.gd` | Any number of rows in a `roll` of `screen.gd`, of which only those near what is seen exist |
| `settings.gd` | Rows as data. `Settings.standard({"window", "loc", "names", "buses", "touch"})` has those that every game needs. `of`, `put`, `reset`, `snapshot`, `restore`, `try_out` and `settle`. Tells `changed(id, value)`. A row of kind `data` holds a plain value that no control shows, checked by its `fits`, such as where the touch buttons stand. A `do` whose `does` takes an argument gets the settings |
| `settings_screen.gd` | Draws a `settings.gd`, and the keys and buttons of a `keys.gd` with listening, swapping and resetting |
| `words.gd` | The one table of what these screens say by themselves, in plain English. To translate or polish, put the same `ui.` keys into the game's own language tables. `tests/anka_screens_words.json` has French and Vietnamese to begin with |
| `screen.gd` | What they share. A screen of the game's own that extends it gets all of the next section, `lay_over(other, opens)` to put another one on top, and `here(button)` for the tab that is open |

```gdscript
# In a CanvasLayer over the game. Each gets the game's words and keys.
for one in [choice, card, paper, menu]:
	layer.add_child(one)
	one.loc = loc
	one.keys = keys
settings = Settings.new(Settings.standard({"window": get_window(), "loc": loc, "names": {"en": "English"}, "buses": {"Master": "set.all"}}), keys)
settings.restore(keep.read("settings"))
settings.changed.connect(func(_id, _value): keep.write("settings", settings.snapshot()))
settings_page.settings = settings
menu.pages.pause = {"rows": ["resume", "settings", "quit"]}
menu.pages.settings = {"screen": settings_page}
```

### What every screen does

- **Focus.** One thing is lit at any time, also after a click, a change of language or a screen that closes over another. The mouse moves the same light. An arrow cannot leave the screen. Godot binds neither `ui_accept` nor `ui_cancel` to a gamepad, so `screen.gd` gives them the two lower buttons, and repeats a held direction.
- **Back as it was.** Screens lie on a pile. The top one hears the keys and only its clock runs. When the last closes, focus, mouse mode and `SceneTree.paused` are what they were, also if it is freed or closes out of turn.
- **The world.** An open screen pauses the tree. Set `holds = false` for a question in the middle of a chase. Then the game asks `Screen.any_open()` before it moves somebody: keys that were pressed do not reach `_unhandled_input`, but a game that polls sees them. Shader time is not stopped.
- **Words.** A word is a key of the loc table, a pair such as `{"en": ..., "fr": ...}`, plain text or a `func() -> String`. Everything is said anew when the language changes.
- **Lists under a finger.** `roll()` gives a list that a finger pulls (`pulled.gd`): its first nine points decide whether it pulls the list or moves the slider under it. Mouse, wheel, keys and gamepad do what they did.
- **A game that is drawn for one size and stretched** shows letters of 9 points between black bars on a phone. `Screen.fit_points(window)` makes one unit one point and fills the glass until `Screen.unfit(window)`, and follows the window
  meanwhile. Call the first when `keys.device` becomes `"touch"` and the second when it is something else.
- **Size.** Sizes are points, and `Screen.point(control, room)` is the one answer for everything that lies over a game: at least the pixels that the screen has for a point (2 on a Mac with a Retina screen,
  3 on many phones, 1 on Linux), and more in a large window, as 1280 by 720 points fill it. `Screen.density` overrides what the screen says: a test or a capture sets 2 or 3 and gets the layout of such
  a screen on any machine (`starter/story` takes `-- --scale 2`). A screen's `unit()` is that point, and less in a window under 360 by 320 points, where type and room shrink together
  (`Screen.compact`), never so far that the smallest kind of letters falls under 11 points. Buttons keep 44 real points there (`least()`). `Look.text_scale` is 0.8 to 1.5. Long things scroll, and
  the page follows the focus. Page Up, Page Down and the right stick move long text.
- **Shape.** `low()` is a phone that lies (less than 540 points high and wider than high): things stand beside each other. `narrow()` has fewer than 600 points across, as a phone that stands:
  tools become icons, the names of the settings pages a row above them. `tight()` has fewer than 360: plates and buttons keep half of the room inside them (`Look.theme(unit, true)`), and the
  hints of keys are left out, so that words keep theirs. `cramped()` is also true when large letters leave a phone fewer than 360 points for
  words: pictures in lists go, and Reset this page is its sign alone. `whole_words(title, width)` makes a title smaller until its longest word fits. No layout breaks a word into letters, down to a
  window of 195 by 422 points.
- **Notch.** Android and iOS are asked, and in a browser `tools/play/web/shell.html` is. `Screen.insets = Vector4(left, top, right, bottom)` in pixels answers for anything else, set again with `Screen.refresh_all()` when the window changes, and `Screen.density` says how many pixels a point has where the system does not know.
- **Motion.** A short fade when something opens, and none with `Look.calm`. The bar of a time limit still moves.
- **A key too many.** A question, a card and a paper take no answer in their first 0.3 s (`guard`), so that the key that ended a line does not choose.

### Time that runs

- A question with `seconds` shows a bar and the seconds. The last five are in the colour of danger and heavier. The time is read out as it begins, at ten and at five, and not every second.
- A card with `passes` stays at least two seconds and one more for each 18 letters, however few seconds the game gives it. Its bar, and Keep open beside Continue, show that it will go.
- Both take longer by the setting `patience`: twice, or without an end. Neither runs under another screen or while another window has the focus. `strict` of a question is for a clock that the story itself needs.

### Somebody to dress, and the first page

```gdscript
menu.pages.new = {"figure": viewport_container, "figure_says": func(): return menu.values.get("name", ""), "turns": true, "rows": [
	{"id": "name", "write": true, "says": "hero.name", "value": "Ada", "most": 12, "check": func(text): return "" if free(text) else "hero.taken", "offers": ["Ada", "Ben"]},
	{"id": "coat", "says": "hero.coat", "value": "red", "pick": [{"id": "red", "says": "coat.red", "colours": [Color.RED]}, {"id": "rain", "says": "coat.rain", "shut": "coat.later"}]},
	{"id": "start", "main": true, "needs": ["name"]}]}
menu.changed.connect(func(id, value): dress(menu.values))
menu.pages.title.compose = {"side": "right", "stand": "bottom", "size": 76, "over": "game.studio", "note": "game.subtitle", "ground": 0.6, "plates": true}
```

- **The figure** is a `Control` of the game's own, such as a `SubViewportContainer` with its actor. It is made once and lives through every rebuilding, and is freed with the menu. `true` means somebody in the world behind the menu: nothing is darkened then, and `figure_room()` says
  where to stand. It is beside the page, or above it where the window is upright.
- **A name** is counted in letters as a reader sees them, and what is wrong is said in words under the line. `needs` of the main row leads back to it. The line opens without a caret, so that a phone keeps its keyboard until somebody taps. A gamepad cannot type: give `offers`, names that a button goes through.
- **`lit`** tells what has the light, for a camera that looks at the arena that one might choose.
- **`compose`** has `side` (left, middle, right), `stand` (top, middle, bottom), `size`, `wide`, `over`, `note`, `ground`, `shade`, `plates` and `head` (a Callable for a title of your own). Where there is little height the quiet words go first and then the name gets smaller, for the rows are what the page is for.
- The `main` row stays below a list that scrolls, except on a lying phone and in the smallest window, where it is the last of the list.

### One theme

`Look.theme(unit)` makes one Godot `Theme` from the colours and faces of `look.gd`, and nothing else. Set those before the first screen opens, as for the panels: `Look.ink`, `quiet`, `plate`, `edge`, `accent`, `danger`, `shade`, `paper`, `paper_ink`, `corner`, and `Look.set_type(title, plain)` for a game's own fonts, which keep the letters of ours behind them. A light plate with dark ink works as well as the other way round. `Screen.refresh_all()` shows a change at once.

An accent may be too pale to be read. `Look.legible(colour, ground, least)` moves it towards black or white until it has the contrast of 4.5 for words or 3 for marks, and leaves one that can be read alone. `label`, `stack`, `panel`, `sign_of`, `padded` and `subtitle` are the builders. `Look.subtitle(words, unit, size, ground)` is what the settings show as a sample: use it for the game's subtitles too.

### Settings

- `put` refuses what a row cannot have, and applies the rest at once. `reads` tells what is true now for what also changes elsewhere, such as full screen and the language.
- A `risky` row asks whether all is well and goes back by itself after ten seconds. Until the player says yes the old value is what `snapshot` gives, and no setting lengthens that time.
- `snapshot` has only what differs from the first values, as plain data that also survives JSON. `restore` drops a value that a row can no longer have, gives its id back, and hands on what belongs to rows that this version does not know.
- What the game itself does with `shake`, `sensitivity`, `invert` and the subtitles it reads with `of`. `text_scale`, `calm`, `patience`, the buses, the window and the language need nothing more.

### Cost and limits

- A screen is built again after a change of size, language, device or setting, and otherwise only draws. Measured on a laptop with twelve threads that other builds were using (Godot 4.7.2, headless, nine times each): a card of 30 controls 4 to 75 ms, middle 9, a question of 54 14 to 38 ms, middle 25, and the page of keys with 121 controls 25 to 94 ms, middle 37. That is a frame or two when it opens and nothing while it stands. Closed, it costs nothing. On a phone nobody has measured it.
- Opening one of the newer kinds, in the same way in a quiet minute, twelve times each in both games: a question with six or ten answers and a way out 5 to 8 ms, a card that passes 3 to 4, a chat 3 to 5, a table 8 to 14, a page with a figure and a name 9 to 13. A `presenting.gd` without a signal asks its queue once a picture.
- A name cannot be typed with a gamepad or read by the keyboard of a phone in any test: no real phone has shown whether its keyboard covers the line. That a clock stands still while another window has the focus needs a display and is not tested.
- Save slots read every save in full, since a `keep.gd` has no headline. Keep them to a handful or the page opens late.
- No deleting of saves: `keep.gd` has none.
- A stick that walks can be seen on the keys page and not changed there. Key names (`Enter`, `Shift`) come from Godot and are not translated.
- Right-to-left scripts follow Godot's own mirroring and nobody has looked at them. No real gamepad, phone or screen reader has been tried, only their events.
- A browser may refuse to catch the mouse again after Escape. That is its rule, and the next click does it.
- Considered for chats, badges and forms: Dialogic 2 and Dialogue Manager (both MIT). Not used: both are editor plugins with an autoload and a format of their own for the story, and what was missing here was only how a sheet looks. Godot's `RichTextLabel` has tables, without a fallback for a narrow screen.
- Considered: [Maaack's Menus Template](https://github.com/Maaack/Godot-Menus-Template) (MIT). Not used: it is scenes, autoloads and an editor plugin around `InputMap` and one global settings file, which this addon does without. Its cases were taken as a list to check against: the focus after a closed window, a first press that is swallowed while listening for a key, no Quit in a browser, and a question before leaving.

`tests/anka_screens.gd -- FOLDER` drives two invented games by synthetic keys, mouse, fingers and gamepad. `-- --pictures FOLDER` with a display draws every screen of both at six sizes, and `--only choice,paper-chat --at 1280x720` some of them. Look at them after a change.

## The journal

`journal.gd` is a book that the player opens: what to do now and what came of the rest, who they have met, papers to read again, the map, and lessons learnt. It reads what the game knows and decides nothing. Nothing of it
exists until a game adds it.

```gdscript
journal = Journal.new()
journal.loc = loc
journal.keys = keys
journal.line = line                                        # journey/line.gd, before its first tick
journal.people = func(): return met                        # [{"id": "ines", "name": "ines.name", "note": "ines.trade", "picture": photo, "stands": "ines.trusts", "knows": ["ines.1", {"text": "ines.2", "when": ["fact storm"]}]}]
journal.papers = func(): return Journal.found(line)        # papers that the line has shown, or dictionaries of paper.gd with a "note"
journal.lessons = func(): return Journal.learnt(line)      # or [{"id", "title", "text", "action"}]
journal.map = {"ground": ground, "at": func(): return {"at": Vector2(x, z), "yaw": yaw}, "pins": pins, "credit": "map.credit"}
journal.closes = "journal"                                 # the row of keys.gd that opens it closes it too
layer.add_child(journal)
journal.closed.connect(func(): save.journal = journal.snapshot())
# When a save is read: line.restore(save.line), then journal.restore(save.get("journal", {})).
# When the key is pressed: journal.open(), or journal.open("people", "ines"). journal.news() is a number for the button.
```

| Section | What it reads |
| --- | --- |
| Missions | The stops of the line that have begun, in the order now, also open, left for later, done. Of a stop `name` and `note`, of a step `text` and `help`. A stop whose last step was lost is lost. The card of a mission that is over can be seen again, if it was one of its beats |
| People | `name`, `note`, `picture` (a texture, or a Callable that makes one when its row is seen) or the initials, `stands` if the game wants it said, `knows` |
| Papers | What `paper.gd` takes. It opens there, and comes back to the same row |
| Map | `ground` and `at` as `chart.gd` takes them, north up. `pins`: `{"id", "at", "letter", "says", "colour"}`. A pin with the id of a mission or a person gets a button there that leads to it |
| Moves | `title`, `text`, `note`, `group`, `picture`, `actions` (ids of `keys.gd` or words, drawn as caps one after another), and `shut` for one that is not learnt yet, which says why |
| Lessons | `title`, `text`, and `action` for the cap of its key. `fingers` is the text for somebody who plays with them |

**A game that keeps its own lists** needs no `line`. `Journal.taken(all, have, {"title": "name", "group": "school"}, "not.yet")` makes rows out of everything there is and a Dictionary or Array of what the player has, in the order in which it was got.
`asks` answers the conditions in `when`. `new` of a row is the game's own memory of what was looked at, and the signal `seen(section, id)` tells it what was. A `group` puts a line over the first of its rows.

- **A section with nothing in it has no tab**, whether the game left it out or nothing is known yet. A book with nothing at all says so once. The tabs are renamed by the keys `ui.journal.*` in the game's tables.
- **No spoilers.** A mission is there once the line has started it, and a step once it was the current one or is over. `line.gd` counts every step of an ended stop as done, also a way that nobody went, and again after each `restore`. So the
  journal listens to the line from the start and keeps in `snapshot()["told"]` what really began. Without that record, as in a save from before there was a journal, a way whose `requires` do not hold is left out.
  People, papers, lessons, pins and single facts may have `when`, in the words of `line.gd`. Without a line no such condition holds.
- **New** is what was never looked at, or has changed: another step, another fact, other words. How somebody stands to the player is no news. What is shown counts as seen at once and keeps its mark until one goes on, and all pins do so
  together. The marks compare what was handed over, so hand over keys or pairs: plain text that the game translates itself would be new in every language. `see_all()` is for a save from before there was a journal.
- **Hands.** Arrows, cross and stick walk the list, and what has the light is shown beside it. Right and left go over and back. Page Up, Page Down and the shoulders turn to the next section, Home and End go to the ends. A mouse that only
  passes over a row lights it, and a click chooses. The wheel and a finger take the light along. On a phone that stands, and with large letters, the list and one thing take turns, and nothing counts as seen by going past it.
  On the map: drag, two fingers, wheel, + and −, W A S D, right stick and triggers.
- **The game goes on behind it** with `holds = false`. Then call `refresh()` when something has changed.

**Cost.** Only the rows near the window exist, never more than 40 of 300 in the test. Measured headless in Godot 4.7.2 on a computer with twelve threads, nine times each. First the least and the most in a quiet minute, then the most while other builds filled it:

| | A handful of everything | 302 missions, 300 people, 300 papers, 300 lessons, 40 pins |
| --- | --- | --- |
| `open()` | 7 to 9, 115 ms | 30 to 31, 101 ms |
| The first picture after it | 4 to 5, 37 ms | 11 to 21, 47 ms |
| Another section | 7 to 8, 147 ms | 16 to 17, 67 ms |
| One row on | 3 to 4, 38 ms | 5, 27 ms |
| A picture while nothing happens | 0.01, 0.03 ms | 0.01, 0.02 ms |
| `news()` | 0.2 to 0.5, 2.7 ms | 15 to 17, 33 ms |

On a phone nobody has measured it. `news()` looks at everything that was handed over, so call it when something happens and not in every picture.

**Limits.**

- It offers nothing to do but to read, look and go to the map: no tracking, no choosing of a way, no waypoint, no search. Those are decisions, and a second game has to ask for them first.
- A mission that the game ends with `complete_stop(id, false)` tells nobody, and then only `requires` keeps a way back that nobody went.
- `lesson_card.gd` could not be used for the lessons: it has one width and one size of letters, and says "Hide tips". `story_card.gd` shows the card of a mission that is over, and the steps are rows of the journal's own.
- Opening hours of a mission are not shown. The ground of the map is made the first time that it is opened, and again only for another journal. Zooming makes its streets anew, as on the small chart.
- No real phone, thumb, gamepad or screen reader has tried it, and nobody has looked at it from right to left.

`tests/anka_journal.gd` plays a harbour on foot with a handful of things in French, and a race through a desert with three hundred of each in Vietnamese. `-- --pictures FOLDER` with a display draws every section at five sizes.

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
| `chart.gd` | `show_ground` once: route, water, sand, parks, houses, streets, in metres as x and z. `show_place(at, yaw, along, title, state, below, clock)` every frame, the last for the time of day in the lower right corner. `pins`, `head_for`, `day`, `zoom_by`. `show_route(line)` changes the way and leaves the ground as it was made. `Chart.lanes(net)` makes the streets out of a town's network. `bare`, `north`, `aside` and `larger` make it the large map of a book, `extent()` is how far its ground goes and `pin_at(point)` what is under a finger. The ground is one mesh for each colour, so 2,700 houses cost as much as ten, and nothing is fetched while one plays |
| `tuck.gd` | Any of these, or a panel of your own: `add("map", chart, "Map", SIDE_LEFT)` once and `lay(area, dt)` after you have placed them. A small button puts a panel away to a tab on that edge, a press on the tab fetches it. `away()` is for the save, `put(names)` from it. The panel keeps its own `visible` and `modulate` and lies beside the screen while it is away. One that is hidden for another reason has neither |
| `titles.gd` | `show_title({"kicker", "title", "body", "grand"}, 0, 3, 0.4)`: a film's title over the picture, with bars, how many follow and a button to leave. The game moves its camera by the same number |
| `card.gd` | `show_card({"kicker", "title", "story", "photo", "credit", "focus"}, "3 / 12 visited")`. Tells `asked("next")` and `asked("back")`. The player folds it to a tab |
| `lesson_card.gd` | A small optional key card (`292` pt wide, less with `width` in a narrow window) that wraps text and emits `dismissed` on click. `present(row, full, cap, fallback_key := "Look", hide_label := "Hide tips")` redraws only when text, key cap or dismiss text changes; `fits()` checks every wrapped line and header against the card width. `unit` is pixels of a point, and `size` is in pixels |

`tests/anka_panels.gd -- FOLDER` draws all of them for two invented places. `tests/anka_story_shell.gd` checks `spots.gd`, `marks.gd`, `loc.gd`, `lesson_card.gd` and Vietnamese/Latin-extended glyph coverage in `look.gd` across two invented settings. Whoever shows map data writes its credit beside the map: OpenStreetMap asks for it.

### Fonts and other scripts

The fonts are Barlow, Barlow Condensed and Inter under the SIL Open Font License 1.1: each family lies beside its `LICENSE`, and `fonts/CREDITS.md` records maker, source address, date, licence and SHA-256 of every cut. `tools/play/package_mac.py` puts both into the notices. They are resources made by `tools/fonts.gd`, so that they need no import and a fresh checkout runs at once.

Each of the five Latin base faces (`TITLE`, `STORY`, `LOGO`, `NUMBER`, `PLAIN`) attaches its Vietnamese and Latin-extended cuts from the same family as fallbacks at load time (193,984 bytes added across ten `.res` files), and `Look.inter(weight)` applies the requested `wght` variation to Inter's Vietnamese and Latin-extended fallbacks as well. Latin text hits the base face first and renders unchanged.

For another script (Japanese, Arabic, Korean, Devanagari, and so on), load your own `FontFile` and call `Look.add_fallback(font)` once at startup: it appends the fallback to all five base faces and to every cached or future `Look.inter(weight)` face. Set `marks.font = Look.PLAIN` (or another `Font`) on `marks.gd` so marks draw Vietnamese and other scripts instead of `ThemeDB.fallback_font`.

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
