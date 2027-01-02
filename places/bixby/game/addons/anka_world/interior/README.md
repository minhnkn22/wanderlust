# interior

For cabins and rooms lit only through glass, furnished rooms out of a file, and data-driven multi-storey buildings.

- `windows.gdshaderinc`: give the corners and transmission of up to eight panes with `windows.gd`, whose `glaze()` also works out what every pixel would otherwise repeat. `anka_window_light()` returns how much of the sky a surface receives through them, by their true solid angle, and from which way, `anka_window_pair()` the same for a surface and the relief on it at the price of one, and `anka_window_ray()` what a mirror ray or the sun sees through them. Without it a polished surface in a car mirrors the open sky, as if there were no roof, and looks like plastic.
- `grain.gd`: the pebble of moulded trim as a normal map.

Panes are flat quads and what lies outside is one sky colour and one sun. Light that bounces between seats is not modelled; the caller adds a fill.

For rooms that [tools/interior](../../../tools/interior/README.md) made from numbers:

- `furnished.gd` opens `NAME.json` and the GLB beside it, imported or fresh from the tool. `data` and `blocks` go to `handling.gd`, `floors`, `blocks` and `data.grid` to `walking`, and `light(sky, lamps)` sets the baked light.
- `baked.gdshader` is what the finishes then wear: colour, picture and baked light, without gloss or relief.

For a whole building with rooms, stairs, doors, baked light maps and eye-from-outside adaptation (`rooms.gd`):

- `rooms.gd` (`Node3D`) loads a building from a JSON file, a Dictionary, or a `.tscn` shell (`Floors`, `Solids`, `Anchors`).
- Supports `parts` (multiple `Furnished` rooms with finish overrides/pictures/scan grain and `strip_finishes`, direct `.glb` / `.glb.bin` / `.glb.gz.bin` meshes with plain finishes or baked `light*.png`/`tint*.png` maps), multi-storey `floors` with `storey: [low, high]`, stepped `stairs` flights walkable by `walking/walker.gd`, solid `solids`/`blocks` walls (one with `"overhead": true`, such as the wall over a door, stops nobody who walks and keeps the eye behind them out; a `.tscn` shell says the same with a group `Overheads`), named `anchors`/`places`, manual and automatic proximity `doors` (with hinged leaves, doorway clearance guard so a door never traps a body, and `scene_running` refusal), `rooms` XZ polygons with `shut`/`open` acoustic loss, `inside`/`stairwells` boxes, `reach` proximity streaming (`near(eye)`), where a second argument, `near(eye, true)`, spreads the scene file, the building and what stands outside over several calls, and eye-from-outside light dimming & storey visibility culling (`step(dt, eye, actor, daylight)`).
- Works standalone (`add_child(r); r.open(spec); r.attach_to(ground)`) and inside `story/story_game.gd` when `place.json` declares `"buildings": [...]` (loaded lazily; zero cost and excluded by `tools/play/engine.py` when unused).
- Limits: doors swing around a single vertical hinge axis and do not push dynamic physics bodies; `stairs` generate stepped floor boxes rather than sloped nav-meshes; custom room shaders beyond `baked.gdshader` stay with the place.

`tests/anka_interior.gd` uses two furnished places without a screen, `tests/anka_interior_views.gd` takes pictures of one, and `tests/anka_rooms.gd` tests `rooms.gd` across two unlike invented buildings (a two-storey mountain inn and a rotated ferry quay terminal), standalone and inside `story_game.gd`.
