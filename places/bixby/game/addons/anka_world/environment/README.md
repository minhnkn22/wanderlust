# Atum World environment field

Outdoor sky visibility and canopy shade around a moving focus, for surfaces
that cannot work them out themselves: ground under card vegetation, the foot
of a wall, the inside of a shrub drawn as three crossed quads.

The folder depends on nothing outside itself: no game script, data file,
asset, coordinate origin or region. A region adapter tells it what stands on
the ground and binds the materials that should read it. Malibu's adapter is
`godot/malibu/landscape.gd` in the Wanderlust repository.

## What it produces

Two square clip levels follow the focus. Each is one RGBA16F texture:

| Channel | Meaning |
| --- | --- |
| red | Share of the sky a level patch of ground sees here, 0 to 1 |
| green | Share of direct sun the foliage toward the sun lets through |
| blue | Height of the canopy or structure over the ground, metres |
| alpha | Ground height relative to the level's reference height, metres |

Defaults: a near level 192 m across at 1024 texels (0.19 m) and a far level
1024 m across at 512 texels (2 m). The far level carries no canopy shade,
because its texels are larger than a crown.

## How it works

1. `field_height.gdshader` and `field_canopy.gdshader` draw heights from
   straight above into a private `World3D`: ground, then everything standing
   on it, then the undersides of open structures from straight below.
   Foliage crowns are point sprites carrying their own depth, since cards
   have no footprint.
2. `field_merge.gdshader` joins the three pictures into ground height, top,
   underside and porosity. Anything that reaches the ground and rises less
   than `ground_step` becomes a step in the ground: a kerb, a slab.
3. `field_resolve.gdshader` turns heights into the four channels. Sky
   visibility looks along 12 directions at 5 distances and fills 6 elevation
   sectors per direction, so a wire, a canopy roof or a raised crown blocks
   only the band of sky it covers. Heights are measured from the ground's own
   tangent plane, so a smooth slope does not shade itself. Canopy shade
   marches toward the sun through foliage only; solid structures are left to
   the shadow map, which draws them sharply.

A level is redrawn when the focus crosses its snap step, when something
registered inside it changes, or when the sun has moved by `sun_step`. The
work is spread: one pass per `update()` call, and the resolve in strips of at
most `resolve_budget` texels. Surfaces keep reading the previous picture until
the new one and its frame are swapped in together.

## Using it

```gdscript
const Field := preload("res://addons/anka_world/environment/field.gd")

var field := Field.new()
add_child(field)
field.setup({"floor": -32.0})            # any DEFAULTS key may be overridden

field.add_ground(terrain_mesh, transform)
field.add_occluder(house_mesh, transform, Field.SOLID)  # reaches the ground
field.add_occluder(roof_mesh, transform)                # OPEN: underside measured
field.add_canopy(PackedFloat32Array([x, underside, z, top, radius, ...]))

field.bind(material)                     # a ShaderMaterial that includes the field
field.update(focus, sun_direction, share_of_direct_sun)   # every frame
```

`add_*` return a handle for `remove()`. `settling(focus)` is true while a
level still has work, for captures that must wait. `read()`, `read_heights()`
and `sample()` read a level back for tests.

In a spatial shader:

```glsl
#include "res://addons/anka_world/environment/field.gdshaderinc"

vec4 env = anka_field(world_position);          // sky, sun, canopy height, ground height
vec2 cover = anka_field_occlusion(env.x, env.y);
AO = cover.x;
AO_LIGHT_AFFECT = cover.y;
```

- `anka_field_surface(world, world_normal)` is the lookup for anything that
  is not the ground: a wall is read a step in front of itself and opens up
  with height, a roof is open, the floor under it is not.
- `anka_field_wall(world, world_normal)` is the same for tall plain walls. The
  field is sampled in a pattern of four by four texels, and a wall draws one
  spot of it out into a streak. Four lookups along the wall take it out.
- `foliage.gdshaderinc` adds `anka_foliage_light(world, crown, deep)` for
  cards and shells: depth below the canopy top where the field reaches, and
  the plant's own root-to-tip fallback beyond it.
- An unbound material reads a fully open sky, so a shader may include the
  field before any adapter exists.

`grounding.gd` gives a `StandardMaterial3D` the same treatment.
`Grounding.convert(material, cache)` returns a `ShaderMaterial` on
`surface.gdshaderinc` with the same parameters, or `null` when the material
uses a feature that shader has no code for (`Grounding.obstacle()` names it).
Nothing is approximated silently. Supported: albedo colour and map, linear
vertex tint, roughness, metallic, specular, additive emission colour, normal
map, world triplanar, alpha scissor, back or no culling, mipmapped linear or
anisotropic filtering.

## A whole town that stands still

`still.gd` gives the same shaders one map that `tools/finish` worked out beforehand for all of a town: sky share, height of what stands there, ground. Nothing is drawn at
run time and nothing has to settle. It counts four tenths of what is hidden as thrown back by walls, and tells the shaders that a wall takes half of the sky from the ground at its foot and not from itself (`anka_field_foot`). It knows no shade of a moving sun under trees, and a tree that is planted later is not in it. Bind one of the two, not both.

## Profile

| Key | Default | Meaning |
| --- | --- | --- |
| `levels` | 192 m / 1024, 1024 m / 512 | Side, texels and snap step of one or two levels |
| `floor` | -64 | Lowest world height captured; the range is 256 m above it |
| `height_snap` | 8 | Heights are stored relative to the focus height rounded to this |
| `ground_step` | 0.3 | Grounded structures lower than this count as ground |
| `canopy_porosity` | 0.3 | Share of sky light a crown lets through |
| `canopy_dome` | 0.45 | How far a crown's rim drops below its top |
| `canopy_density` | 1.1 | Extinction of direct sun per metre of crown |
| `sun_floor` | 0.16 | Least direct sun a canopy leaves |
| `sun_reach` | 14 | Horizontal metres searched toward the sun |
| `visibility_floor` | 0.1 | Least sky share; stands for light bounced under cover |
| `contact` | 0 | Share of sky occlusion that also dims direct light |
| `sun_step` | 0.008 | Radians of sun movement before canopy shade is resolved again |
| `resolve_budget` | 180000 | Texels resolved per frame |

## Tests

From the Wanderlust repository, with any project that holds this addon:

```sh
godot --headless --path <project> --script godot/tests/anka_environment.gd
godot --path <project> --script godot/tests/anka_environment_views.gd -- <empty directory>
```

The first checks bookkeeping, the material conversion and that every shader
parses. The second needs a GPU: it builds two data-only places that differ in
origin, slope and level size, reads the field back and checks it as numbers
(open ground, falloff beside a wall, under a roof, a wire, a shrub, a raised
crown, a low slab, a retaining step, re-centring, a sun-only update, removal).

## Limits

- A height field: one ground level, one top and one underside per texel.
  Stacked decks, tunnels and rooms are not described.
- Thin walls and fences are under-sampled between 0.6 and 2 m from them.
- Foliage crowns are discs with a rounded top. Shade pools are soft blobs.
- The engine dims ambient light at least as much as direct light
  (`AO_LIGHT_AFFECT`), so shade thrown across open ground by a low sun also
  dims its skylight. `ANKA_FIELD_OPEN_SUN` bounds the error by letting open
  ground keep 0.55 of its sky as sun.
- After a jump the field needs about 18 frames for both levels. Until then
  surfaces read the previous picture, or an open sky on the first frames.
- Dynamic objects are not registered. A parked car casts no field shade.

## Hidden windows

A minimised or covered window keeps processing and draws nothing. The field,
the ground cover mask and the room solver each prepare a picture over several
drawn frames, so they ask `drawn.gd` before every step and wait while nothing
is drawn. New work of that kind should do the same: keep one instance and
step only when `next()` is true.

## Rooms and canopies

The field describes open ground under a sky. Indoors most light has bounced,
and under a canopy it comes up from the paving. `bounce.gd` works that out
and `room.gd` wraps it with lamps and an adapting eye.

| File | Role |
| --- | --- |
| `bounce.gd` | Grids of light probes in one to four boxes of air, traced on the GPU against the place's own meshes and relit when the sun, sky or lamps change |
| `bounce_kernel.gd` | The compute kernel, as text so an export carries it |
| `bounce.gdshaderinc` | What a surface shader reads: `anka_bounce_at()`, then `anka_bounce_light()` for any direction |
| `room.gd` | One data record: boxes, lamps with day and night levels, the enclosed part and how far an eye adapts in it |

```gdscript
const Room := preload("res://addons/anka_world/environment/room.gd")
var room := Room.new()
add_child(room)
room.setup(place, record)                     # rigid frame, plain Dictionary
room.add_mesh(mesh, world_transform, albedo, tinted)   # opaque meshes, linear colour
room.build()                                  # false where there is no device
room.bind(material)                           # any material with the include
# every frame
rig.local_level = room.adapt(eye, delta, cut)
rig.update_light()
room.update(eye, night, rig.sun_direction, rig.sun_light(), rig.sky_light(), cut)
```

Materials converted by `grounding.gd` read both the field and the volume.
Inside a box the volume replaces sky ambient and sky reflection. Outside it
nothing changes.

A camera cut gives the current solve the rush budget through completion.
A sudden change of ten default relight steps between updates, including a
return after dark, discards unfinished lighting and keeps the geometry
trace. Surfaces use the sky field until the replacement is ready. Gradual
changes accumulate against the last solve so a moving sun allows progress.

**Draw boxes to end inside the walls.** Probes stand half a step in from
each side, so none is in a wall and light cannot cross one. Two boxes may
meet inside the same wall. Give an open side a `fade_low` or `fade_high`
distance over which it hands back to the sky field.

**What to add.** Everything opaque that a ray could meet, with its true
diffuse colour. Leave out glass, foliage cards, decals and anything that
glows. A drawn bulb gives no light: put a lamp in the record where it hangs.
Triangles with no edge over `least` metres are dropped.

**How it is checked.** `tests/anka_room_views.gd` compares the underside of
two canopies, one turned and 4 km from the origin, with the form factor of
the sunlit paving below: 0.85 to 0.99 of it. A coloured floor colours the
soffit in proportion, and a sealed box under a white sky is black inside.

**Limits.** Diffuse light only, at the spacing of the probes: reflections
are a soft guess from the same data, not a picture of the room. Moving
people and doors receive the light but do not block it. Lamps point straight
down or all round. Sky is one colour per moment. One volume can be bound to
a material at a time. Without a rendering device `build()` returns false and
surfaces keep the field.

**Why not the engine's voxel probe.** Tried first in the same test. VoxelGI
returned about a quarter of the light due, changed with voxel size, passed
sunlight through a 0.4 m roof and cost 4 to 12 ms a frame at 1280 x 720 on
an M2. SDFGI had already failed on Metal.

## Scanned surfaces

`scanned.gd` makes a material from a folder that `tools/polyhaven.py` filled: `Scanned.open("res://assets/scans").surface("white_stucco")`. It is laid by place in the world at the size the scan really has, so walls and slabs that meet carry one unbroken surface. Pass `laid := true` for a mesh with a layout of its own in metres. A plain `StandardMaterial3D`, sampled three times a map for the three directions. The repeat shows on a surface many times larger than the scan: break it with a second scan, wear or things that stand on it.

## Planar mirror (`mirror.gd`, `mirror.gdshaderinc`)

Renders the scene a second time from below a horizontal plane into a `SubViewport`, for `lagoon/` water and `paving/` wet streets. One level is active at a time: the nearest water surface in the frustum within `reach` (60 m), or the street plane (`y = 0`) when `wet > wet_threshold` (0.12), eye height `< max_street_height` (25 m), and no water is within `water_priority` (6 m).

```gdscript
const Mirror := preload("res://addons/anka_world/environment/mirror.gd")
var mirror := Mirror.new()
add_child(mirror)
mirror.setup(camera, rig.environment, lakes.water_places())
mirror.street(paving.materials())
# each drawn frame
mirror.step(wet.amount)
```

Call `street()` again as paving loads. New materials immediately follow the wet state and unloaded materials can be freed. Losing the camera stops reflection on the next step. Each `setup()` replaces the water and clears street registrations.

- **Water behind houses.** Set `mirror.sight` after `setup()` to `skyline.sight` (or any `(eye, way: Vector2, far) -> metres`), and water that lies wholly behind houses draws no mirror. `place/mounted.gd` does. In a street 40 m from a lake behind a row of shops the picture stayed the same and went from 35 to 24.7 ms on an M2 (1280×720, full quality, 2,255 to 1,159 draw calls); the look itself takes 0.03–0.1 ms, every eighth picture. Above `skyline.low_height` (6 m) houses are taken to hide nothing. Trees and walls never do.
- **Settings.** `on` (toggle rendering off/on), `fine` (viewport scale, default `0.5`), `reach` (60 m), `cell` (8 m grid), `max_far` (2500 m), `wet_threshold` (0.12), `water_priority` (6 m), `max_street_height` (25 m), `check_every` (8 frames between water scans unless the camera moves > 2 m or turns), `lod_threshold` (8.0), `cull_mask` (defaults to excluding `Surroundings.MIRROR`, `SMALL` and `INSIDE`).
- **Cost & limits.** Draws a second opaque scene pass at `fine` resolution with linear tonemap, no MSAA, no positional shadows, no glow/SSR/SSAO/SSIL/volumetric fog, and coarse mesh LOD when active; `UPDATE_DISABLED` (zero draw cost) when dry and away from water or when `on = false`. Only one horizontal level mirrors at a time. Under `gl_compatibility`, `use_hdr_2d` is disabled (LDR buffer, bright reflections clamp at 1.0).

## Horizon skyline and lamp rings (`skyline.gd`)

Computes 1D 360-degree textures around the eye for water and wet streets when no live planar mirror is active:

- `picture` (`round_size` × 1 `FORMAT_RGF`, in the Compatibility renderer `FORMAT_RGH`, because WebGL 2 does not guarantee linear filtering of 32-bit floats; default 256): `R` = tangent of the building skyline elevation angle, `G` = distance in metres (fallback `trees = Vector2(0.012, 500.0)`).
- `lamps` (`lamp_bins` × 1 `FORMAT_RGBAF`, default 512): nearest unoccluded waterside lamp per azimuth (`RGB` = world head position, `A` = intensity).
- `over_streets` (`street_bins` × 1 `FORMAT_RGBAF`, default 256): nearest unoccluded street lamp per azimuth while `streets = true`.
- `open_to(dir)` reports whether a direction (such as the sun) clears surrounding roofs; `hidden(eye, at)` checks building occlusion against both the skyline ring and the `lies` footprint map.

```gdscript
const Skyline := preload("res://addons/anka_world/environment/skyline.gd")
var skyline := Skyline.new()
skyline.open("res://data/town/buildings.json")   # or Array of {top, fronts}
skyline.hang(lamp_heads, "res://data/lies.bin", town_frame)
# each frame
skyline.step(camera.global_position)
```

Each `open()` joins the previous jobs and clears the tables in place, preserving texture bindings. Call `hang()` for the new place, even with an empty lamp list if you use the footprint map. Set `water_code` and `bank` before `hang()`. Replacing the list discards unfinished work. Changing `streets` clears or refreshes street lamps even at rest.

- **With threads** (`parts = 1`), workers update roofs after `step_distance` (10 m) and lamps after 1 m. The main thread publishes completed textures. Changes to resolution, slicing or lighting may wait for pending jobs. Call `close()` on exit to join jobs and discard unfinished slices.
- **Without threads**, `parts` defaults to 8. Each call to `step` processes up to one slice of walls and one slice of lamp heads. A new lamp pass waits for any pending roof slices, then computes waterside and optional street lamps in turn. Each table takes at most `parts` calls once started. Bin counts need not divide evenly. The lamp pair publishes together and refreshes after `lamp_distance` (2.5 m) or a new roof ring. Use `step(eye, true)` to finish synchronously. At a fixed eye the CPU tables match the worker path. Uploading the roof ring in Compatibility rounds it to half precision.
- Occlusion uses vertical walls and footprint data. Trees, bridges and ground slope are omitted.

## Narrow-street canyon shade and opposite-wall bounce (`canyon.gd`, `canyon.gdshader`)

`still.gd` assumes occluding walls always return 0.4 of the sky they hide and opens facades to full sky within 2.5 m of the ground. `canyon.gd` renders one directional skyline-steepness texture (`canyon.gdshader`, 2048×1024 RGBA16F, `UPDATE_ONCE`) from `still.map`, tightens the sky floor in narrow streets (`throws`, default `0.2`), deepens facade occlusion according to the real height of opposite buildings, and bounces warm sunlight from sunlit opposite walls onto shaded facades (`anka_canyon_back()` in `fronts/cell.gdshader` and `fronts/shell.gdshader`) and onto shaded paving (`paving/laid.gdshader`).

```gdscript
const Canyon := preload("res://addons/anka_world/environment/canyon.gd")

var canyon := Canyon.new()
add_child(canyon)
canyon.setup(still)
canyon.bind(fronts.materials() + paving.materials())
# after a lighting update or in every frame
canyon.light(rig)
```

- Binding or rebinding a material immediately applies the current shade and bounce. Later updates compare daylight, sun direction, direct light colour and energy, `throws` and `paint` through their resulting uniforms. Differences below 0.0005 accumulate against the last values sent. Daylight and bounce crossing zero are exact. Ambient light comes from the environment independently.
- **Off by default.** When `canyon.bind()` is not called (or `canyon.on = false`, or at night), `anka_canyon_shade.x == 0.0` and every shader reads the unmodified field. No global shader parameters and no runtime shader text replacement are needed.
- **Cost & limits.** One `SubViewport` pass at startup (`UPDATE_ONCE`); zero per-frame render passes and zero extra draw calls. Under `gl_compatibility`, `anka_canyon_map` is omitted to keep `fronts/cell.gdshader` and `fronts/shell.gdshader` within the 11-sampler WebGL 2 cap (`anka_canyon_sees()` narrow-street darkening and ground bounce still run; directional opposite-wall height falloff and wall-to-wall bounce stay off).
