# Atum World architecture

Detail for buildings whose massing already exists: real frames in front of
their glass, a rendered wall finish that knows its own edges, pane optics,
lit fittings at entrance doors, and the light lit rooms throw outside.

The folder depends on the environment module (`../environment`) for the sky
share its materials stand in, and on nothing else: no game script, data
file, asset, place name or coordinate origin. A place supplies records and a
style. Malibu's adapter is `godot/malibu/buildings.gd` in the Wanderlust
repository, and its records come from `godot/architecture.mjs`.

## Records

Everything is in scene metres with +Y up. A yaw turns about +Y the way
`Basis(Vector3.UP, yaw)` does: local +X is `(cos, 0, -sin)`, and local +Z,
the way an opening faces, is `(sin, 0, cos)`.

**Run**: a row of panes and leaves fixed to one backing band.

| Key | Meaning |
| --- | --- |
| `at` | First element's foot on the glass face, `[x, y, z]` |
| `yaw` | Heading of the outward normal |
| `proud` | How far the glass face stands in front of the band, metres |
| `band` | The band beyond the run: `[left, right, below, above]` from `at` |
| `finish` | The band's linear colour. Dark is anodised metal, light is paint |
| `seed` | A stable fraction that varies sliders from run to run |
| `screened` | Optional. A screen hangs in front, so members stay shallow |
| `elements` | In order along the wall, each with `kind` (`glass` or `panel`), `u` `[from, to]` along, `v` `[from, to]` up and `out`, its face relative to the glass face. A glass element may carry `room`, a fraction that says how lit the room behind it is (absent or 0 is dark) |

**Door**: `at` (foot of the leaf on its face, centred), `yaw`, `width`,
`height`, `recess` (leaf face in front of the band) and `seed`.

**Wall coordinates**: one `vec4` per vertex in `CUSTOM0` and a `vec2` in
`UV`. `CUSTOM0` is metres along the face, metres up from the block's foot,
the face's width and the block's height (a cap carries its depth as a
negative height). `UV` is a seed for the building and one for the block.

## What it builds

- `frames.gd` `build(runs, style, material)` returns a node of meshes. Each
  run gets jambs, a mullion over every joint, a head, a sloped sill, and for
  sliding panes a meeting stile and pull; a leaf gets a threshold. Members
  reach back to the band and stand `projection` proud of the glass, so the
  glass is set in by real geometry. Groups stop drawing at `range`, fine
  members at `fine_range`, and nothing casts a shadow.
- `frame.gdshader` draws members: vertex rgb is the tint, alpha 1 for
  anodised metal and 0 for paint.
- `entry_lights.gd` places a linear fitting over each door and an omni
  light in front of it. `set_night(level)` brings them on across the
  style's dusk window, each at its own moment; a share of doors stays dark.
  `shadow_range` above 0 lets a light cast shadows within that distance of
  the viewer; the default 0 casts none.
- `window_light.gd` `setup(runs, style)` puts one light on each lit stretch
  of glass, facing out. `rooms` in the style maps a pane's `room` to the
  radiance the pane shows, and a light's energy is that radiance times the
  glass area over pi with inverse square falloff, so the ground in front is
  as bright as the window's solid angle makes it. Lit neighbours of one
  height share a light up to `max_span`; a dark pane or a gap wider than
  `bridge` ends a stretch. `kind` is `spot` (a cosine lobe set back behind
  the glass, cheap) or `area` (the engine's rectangle, exact and about ten
  times the cost per lit pixel). `levels` limits storeys, `screened` is the
  share that passes a screen, and `set_night(level)` scales the light in a
  straight line.
- `wall.gdshaderinc` gives control joints, runoff under a top edge and
  splash at a foot as pure functions of the wall coordinates.
  `anka_wall_trails()` takes the runoff from a photographed mask instead, and
  `anka_wall_age()` is the one place that says how runoff, splash and joints
  change a paint. `fronts/` uses both. A wall shader that mixes them itself,
  as Malibu's `plaster.gdshader` does, can call it and look the same.
- `pane.gdshaderinc` gives each pane its own normal and balances the room
  behind against the reflection in front by daylight.
- `kit.gd` collects the flat-faced solids the two builders emit.

## Using it

```gdscript
const Frames := preload("res://addons/anka_world/architecture/frames.gd")
const EntryLights := preload("res://addons/anka_world/architecture/entry_lights.gd")

var metal := ShaderMaterial.new()
metal.shader = load("res://addons/anka_world/architecture/frame.gdshader")
field.bind(metal)                              # optional: environment field
section.add_child(Frames.build(runs, style.frames, metal))

var lamps := EntryLights.new()
section.add_child(lamps)
lamps.setup(doors, style.lights, fitting_material)
lamps.set_night(night)                         # 0 by day, 1 at night

var spill := WindowLight.new()                 # window_light.gd
section.add_child(spill)
spill.setup(runs, style.windows)               # runs whose glass carries `room`
spill.set_night(glass_night)                   # the level the glass is drawn with
```

A wall shader includes `wall.gdshaderinc` and passes `CUSTOM0`; a glass
shader includes `pane.gdshaderinc`. Both are plain functions and bind
nothing.

### Paint and glass for a street

```gdscript
const Painted := preload("res://addons/anka_world/architecture/painted.gd")

var painted := Painted.new()
painted.setup(palettes, stucco, metres, mean, 0.8)      # the row's picture of palettes; a scanned plaster, its metres and mean colour; age 0..1
Painted.dress(row, {"paint": painted.wall, "window": painted.glass})
painted.light(sky_top, sky_low, daylight, lamps, street) # each frame, or when the hour changes
```

For the fronts of [tools/houses/row.py](../../tools/houses/README.md#fronts-that-a-camera-comes-close-to) built with `near=`. `painted.gdshader` takes the
colour from the picture of palettes and draws what the wall is made of: smooth render, brick in courses, a scanned stucco, lapped boards with a shadow under each.
Rain runs down from every ledge and dirt splashes up from the pavement, because the mesh says how far each point lies from both. `sash.gdshader` draws a
room behind each window from four numbers: a back wall with shelves or furniture, curtains, a blind or slats by its seed, a lamp of its own warmth after
dark, and before all of it a mirror of the sky above and the street below. Three pictures between them (palettes, the scan and its relief). One draw each.

Give every vertex of a window the same colour payload (seed, lamp, kind). `sash.gdshader` reads it flat
so the same blind stays behind the glass when the camera moves. UV and the reflected view still vary across
the pane. This uses the same mesh, draws and textures. On a rendering device run
`godot --path . --script tests/anka_sash_views.gd` to check a lit upper sash and a shop from opposite angles.

`Frames.DEFAULTS`, `EntryLights.DEFAULTS` and `WindowLight.DEFAULTS` list every size a style may
override. The node `Frames.build` returns carries `panes`, `members` and
`triangles` as metadata, `EntryLights` has `fittings`, `lights` and
`lit()`, and `WindowLight` has `lights`, `glass_area` and `lit()`, so a game can report what is loaded and burning.

### Streets of small houses

`homes.gd` draws what [tools/houses/homes.py](../../../tools/houses/README.md) makes of a laser survey.

```gdscript
var homes := preload("res://addons/anka_world/architecture/homes.gd").new()
add_child(homes)
homes.open("res://data/homes")                       # or begin(folder, bits), a few milliseconds in a frame
homes.light(sky_top, sky_low, daylight, lamps)       # when the hour changes
```

Three materials for all of them: `painted.gdshader`, `sash.gdshader`, and `roofing.gdshader`, which draws shingles, clay tiles, gravel, felt and sheet metal by rule, without a picture, and lets each pattern go before it could flicker. `told.walls` are walls to run into.

### Far blocks of authored kit houses

`blocks.gd` merges authored kit houses built offline by [tools/houses/far_blocks.py](../../../tools/houses/README.md#far-blocks-of-authored-kit-houses) into one `ArrayMesh` per `block_size` square (default 64 m, or `<= 0` for the whole district in one draw), so whole blocks at distance render in **one draw call per block or fewer** with outlines, roofs, facade colours and cut-in window openings from the same definition as the near house.

```gdscript
const Blocks := preload("res://addons/anka_world/architecture/blocks.gd")

var far := Blocks.new()
far.block_size = 64.0                    # metres per merged block; <= 0 merges all into one mesh
far.switch_distance = 110.0              # no house turns far nearer than this
far.fade_margin = 14.0                   # cross-fade / hysteresis margin so the switch does not pop
far.tall_limit = 13.5                    # optional: landmarks taller than this stay detailed
add_child(far)
far.open("res://art/far/plain.json", "res://art/far/plain.bin")
far.bind_field(field)                    # optional: environment/field.gd or still.gd
far.bind_rig(rig, 1.0)                   # optional: lighting/light_rig.gd aerial perspective
far.build(buildings)                     # [{"type", "at", "yaw", "stretch"|"scale", "height", "tint"}, ...]
far.attach_near(near_node, pos, height)  # wires visibility_parent for pop-free switch
far.zoom(scope_factor)                   # scales switch range and margin through a scope
far.set_night(night, 1.3, 0.45)          # lights cut-in far windows after dark
```

- **Default or custom material.** Left `null`, `blocks.gd` uses `blocks.gdshader` (works in Forward+ and Compatibility, 3 texture samplers total when bound to field and light rig, cut-in windows on `UV2.x < 0` with night glow and zero coplanar z-fighting). A place with its own surface shader (such as a scanned texture-array material) sets `far.material = my_material` and `far.generate_tangents = true` before `build()`.
- **Transforms.** Non-uniform `stretch` / `scale` transforms normals by the inverse-transpose so pitched roofs keep true lighting; negative scale flips triangle winding automatically.
- **Teardown.** Call `far.clear()` and `Blocks.clear_cache()` when unloading a place to release static form caches.
- **Shadow continuity.** Far blocks default to `cast_shadow = SHADOW_CASTING_SETTING_OFF` because they sit beyond shadow cascades. Set `switch_distance` at or beyond your directional shadow fade distance (or enable `cast_shadow` on `far`) so ground shadows do not disappear at the switch.
- **Cost.** Measured on shared Linux (Godot 4.7.2): offline bake ~91 ms/form (`embreex`) or ~133 ms/form (pure NumPy fallback), 5 building forms (including 24 m towers with 4×6 windows per face) = 16.2 KB gzipped; runtime assembly of 2,400 buildings across 64 blocks = 64 draw calls, 259,200 triangles, ~730 ms one-time build. Per-frame GPU cost is one opaque draw call per visible block (no shadows by default); real-hardware GPU frame times are not measured here.
- **Limits.** Static buildings only (moving doors or animated banners stay separate and attach via `attach_near`). Window openings are axis-aligned in each face's tangent frame and merged within `window_gap` (0.14 m); recessed reveals, brackets and eaves thinner than `min_solid_dim` (0.50 m) are omitted beyond `switch_distance`. Godot measures the distance to the middle of a block, so half the diagonal of the block is added to `switch_distance` and near houses are drawn that much longer: 45 m for a 64 m block, 90 m for 128 m. Small blocks cost draws, large blocks cost near houses. The cross-fade is for Forward+, elsewhere the change is sudden.

Checked by `tests/far_blocks.py` (offline bake, two unlike contexts, GLB round-trip, Embree/NumPy parity) and `tests/anka_far_blocks.gd` (runtime merge, 2,400-building stress, stretched normals, mirrored winding, `visibility_parent` + `zoom`).

## Checks

`anka_architecture.gd` in the Wanderlust tests builds from the records of
two invented buildings and of one of them moved and turned, without a
graphics card. It needs only this folder, the environment module and its
fixture file. `window_light_metal.gd` needs a graphics card and compares
both kinds of window light with the form factor of a rectangle.

## Limits

- Members are boxes: no gaskets, weep holes, beads or curved profiles.
- `sash.gdshader` mirrors two colours, not the street: no house opposite, no car, no cloud is seen in a pane. The room behind is flat: it does not shift as one walks past.
- Glass stays where the massing put it. The set-in depth is the member's
  projection, five centimetres by default, not a cut into the wall.
- Sliders do not open and fittings are one type.
- Wall weathering is a rule, not a simulation: it does not know which way a
  wall faces the weather or what overhangs it.
- An entrance light's shadow comes from a point in front of the leaf, not
  from the fitting.
- Window light casts no shadow by default (`shadow_range` 0): with wind-blown
  planting in range its maps were redrawn every frame. It is direct light
  only, and the lobe is up to 14 % brighter than a true rectangle within a
  metre of a 2 m pane.
- Which rooms are lit and how bright a lit pane is belong to the place's
  glass shader. The module takes both as data.
