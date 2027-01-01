# interface

What a game needs between its world and the player. The starter uses all of it: copy from there.

| File | Does |
| --- | --- |
| `keys.gd` | One list of what every key does. The game asks it what was pressed, and the hints and the full guide are drawn from the same list. Two things on one key at one time are an error at the start. `code(event)` is the key itself, also in a browser, which calls Shift and 4 "$" |
| `legend.gd` | Rows of keys and what they do as one panel. `show_rows([[["E", "Order"]], [["WASD", "Walk"]]])`. Set `columns` to minimum widths for a table, including inter-column gaps. Use `PackedFloat32Array([0])` to fit any number of columns to their contents. Only a change of rows measures the items. Long labels can make the panel wider than the window, so check `size` after `show_rows` and scale it to fit. `text` holds the same words for checks |
| `marks.gd` | Marks over things that can be used. `show_marks(camera, [{"at": point, "key": "E", "label": "Order", "near": 1.0}])`. Below 1 a mark is a dot that fades with distance |
| `dial.gd` | A small panel for the time of day and the rain, over `lighting/clock.gd` |
| `photo.gd` | Photographs without the panels, into the player's pictures, written on another thread. In a browser each is a download |
| `shutter.gd` | One clean frame of this viewport. Hides overlays for the exposure and puts them back even if the renderer stops |
| `prints.gd` | A local album for each save. Keeps one picture per stamp and the most recent loose photographs |
| `keep.gd` | Saved games: read back before they replace the last one, which stays in reserve. One from a newer version, or that cannot be opened, is never touched. An old one goes through your `upgrade`, and what it lacks comes from `like`, the second argument of `read`. `refuse(slot, why)` keeps a game safe that you cannot use today. `all(slots)` gives every one that can be read, the newest first, and `foreign` reads the files of before |
| `away.gd` | In a browser: tells the game that its page is out of sight, so that it saves and pauses, and turns off the sound meanwhile |
| `curtain.gd` | Dark for a moment, while something jumps |

The game decides what is near, what is allowed and which words to use, in the player's language. No mark is hidden behind a wall, so leave out what the player cannot see.
Key caps show what is printed on the player's keyboard. No gamepad yet. A save holds plain values only, never objects: it is somebody else's file.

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
| `look.gd` | One look for all: colours, fonts and icons, which are paths of an SVG. Change `Look.accent` and the others, or add to `Look.icons`, before you make the panels |
| `gauges.gd` | `show_state("8:06 AM", [["food", 0.77], ["battery", 0.4]], "$50.00")` |
| `tools.gd` | `show_tools([{"id": "auto", "icon": "wheel", "label": "Autopilot", "key": "G", "on": false}])`. Tells `pressed(id)`. Let a button call what its key calls |
| `cue.gd` | `show_cue("right", "300 ft", "Harbour Street", "Coast road")`. Without an icon it hides |
| `pace.gd` | `show_pace(45, "mph", "D", 0.3, "Electric estate")`. A sixth value marks the speed that the car holds, as a share like the fourth |
| `chart.gd` | `show_ground` once: route, water, sand, parks, houses, streets, in metres as x and z. `show_place(at, yaw, along, title, state, below)` every frame. `pins`, `head_for`, `day`, `zoom_by`. `show_route(line)` changes the way and leaves the ground as it was made. `Chart.lanes(net)` makes the streets out of a town's network. The ground is one mesh for each colour, so 2,700 houses cost as much as ten, and nothing is fetched while one plays |
| `tuck.gd` | Any of these, or a panel of your own: `add("map", chart, "Map", SIDE_LEFT)` once and `lay(area, dt)` after you have placed them. A small button puts a panel away to a tab on that edge, a press on the tab fetches it. `away()` is for the save, `put(names)` from it. The panel keeps its own `visible` and `modulate`, and one that is hidden for another reason has neither |
| `titles.gd` | `show_title({"kicker", "title", "body", "grand"}, 0, 3, 0.4)`: a film's title over the picture, with bars, how many follow and a button to leave. The game moves its camera by the same number |
| `card.gd` | `show_card({"kicker", "title", "story", "photo", "credit", "focus"}, "3 / 12 visited")`. Tells `asked("next")` and `asked("back")`. The player folds it to a tab |

`tests/anka_panels.gd -- FOLDER` draws all of them for two invented places. Whoever shows map data writes its credit beside the map: OpenStreetMap asks for it.
The fonts are Barlow, Barlow Condensed and Inter, Latin letters only, under the SIL Open Font License: each lies beside its `LICENSE`, which `tools/play/package_mac.py` puts into the notices. They are resources made by `tools/fonts.gd`, so that
they need no import and a fresh checkout runs at once. A language with other letters needs its own font in `look.gd`.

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
