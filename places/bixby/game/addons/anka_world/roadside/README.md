# roadside

What stands along streets, on beaches and in parks, out of numbers. Every maker in `kit.gd` takes a style over its defaults and returns one mesh of one surface, so that a
whole town's lamps are a handful of draws with a MultiMesh and `ware.gdshader`. The origin is on the ground and +Z faces the street or the user.

| File | Makes |
| --- | --- |
| `kit.gd` | `lamp` `signal_post` (with `arm_side` for right/left traffic) `post` `hydrant` `shelter` `bin` `charger` `bollard` `planter` `booth` `lift_gate` `lounger` `parasol` `railing` `fence` `hoop` `goal` `net_posts` `play_tower` `swings` `cable_pole` `cables` `manhole` `drain` `pit` `tub` `lamp_arm`, for depots and building sites `open_roof` (with `open_roof_posts` for what stops wheels) `crane` `hoarding` `cabin`, and `pane` for plates and nets |
| `trade.gd` | What people sit on, eat at and sell from (`stool` `chair` `table` `cart` `stand` `heap` `crates` `easel`), and what hangs on walls: `downpipe` `spout` `gutter` `meters` `step` `gate` `creeper` |
| `grounds.gd` | The edge of a school, a temple and the like (`bay` `pier` `gate`), `porch` `flagpole` `rack` `stakes`, its name in letters and its court, out of what [tools/grounds](../../../tools/grounds/README.md) has planned. `furnish()` makes the edge stop people and cars |
| `bars.gdshader`, `bars_far.gdshader` | Thin upright bars and their rails that stay whole while the eye moves. `grounds.gd` gives a bay as `bay(said, long, false)` (its wall), `bars()` and `pane_of_bars()`. Where a bar is narrower than `thinnest` pixels (0.7) it is left out as steel, and the pane of its bay shows how much of each pixel the bars cover, front and side, each in its own light. Shadows are always those of the steel. `finish.gd` does it for every edge with bars. 0 for `thinnest` keeps the steel everywhere |
| `goods.gdshader` | Pictures on trays and menu boards: one of many below each other, chosen by each copy |
| `gather.gd` | Many small things of many kinds near the eye, melted by squares into two draws. For what is seen from 75 m. Use `spread.gd` for what is seen from afar |
| `spread.gd` | One thing in many places, in squares of the town: a MultiMesh each, gone beyond the distance that it is seen from |
| `courts.gd` | Tennis, badminton, pickleball, volleyball, basketball (half of it where only half fits), football, table tennis and playgrounds, with lines to the games' rules |
| `lamps.gd`, `pool.gdshader`, `halo.gdshader` | Night light of any number of lamps: real lights without shadows for the nearest, a pool on the ground for the rest (opt-in `cull_pools` drops zero-share near pool quads; `wet_pool`/`wet_specular` dim pools and glare on wet streets), opt-in atmospheric halos (`halo > 0`, 1 MultiMesh draw per `block`, hidden by day) from the exact same lamp list (`heads()`, `nearby_light()`, `unlit_share()`, `exposure_open()`) |
| `beams.gd`, `beams.gdshader` | Night headlight low beams, tail-lamp road glow, vehicle lamp halos and wet-road car lamp streaks (`paving.car_lamps()` / `weather/spray.gd` `set_car_lamps()`) for up to `most` (40) passing vehicles in **1 MultiMesh draw call** (0 by day) |
| `../lamplight.gdshaderinc`, `star.gdshader` | The same lamps on walls, trees and furniture from a map of the town (`lamps.reach(materials)`), and their heads as points that stay a pixel wide from kilometres away |
| `plate.gdshader` | Signs and names out of one picture, one draw for a block of the town. The back is bare metal |
| `mesh_fence.gdshader` | Wire mesh and nets that turn into a veil with distance |
| `signal.gdshader` | Lamps of traffic lights, by the clock until `phase` is given from `streets/traffic.gd` |

Calling `lamps.setup()` again replaces the previous lights, pools, stars, halos and map. Call `lamps.reach(materials)` for the new place. Repeated registrations count once and do not keep unloaded materials alive.

`COLOR.a` of a mesh is its roughness, below 0.3 bare metal, zero the glass of a lamp. `ware.gdshader` accepts `wet` (`0.0` default, up to `1.0` in rain) to darken upward-facing roadside surfaces and soften their roughness when wet. Benches are in `props/bench.gd`.

**Limits.** All proportions are defaults that nobody measured: photograph the real lamp and give its numbers. The pools of far lamps ignore the colour of the ground and shine
through what stands on it. The map of lamplight knows no shadow: a wall is lit on its dark side too.
The pane of far bars is blended: it has no motion of its own for an upscaler that gathers pictures, so it takes over only where a bar has lost its outline anyway. Bars of gates (`gate()`) stand still as
steel at any distance.

## Along a wall or a path

* Build an open run with [rails](../../../tools/grounds/rails.py). Use
  `Kit.rope_rail` for sagging cords through posts. A single surface covers the
  timber and every span. The path and height determine the separate boxes.
* For a footpath, `Kit.lamp` can take `lantern`, `height`, `arm` and an
  `arms` count of one or two. Rotate local X along the pavement. Use
  `Kit.lamp_at(style, arm_index)` for the light positions so the lit glass and
  the sources turn together. The test pair uses 764 triangles. A single
  lantern takes 484. The ordinary road light retains its old pose.
* `Grounds.stakes` supplies the supports for a young tree. Place them with the
  pit and trunk. For a garden gate set a positive `crest` and a `swing` in
  radians on its style. `Grounds.furnish` follows each leaf around its hinge.
  Identical gates marked `repeat` with no sign or panel can share one mesh.
* With a shorter `cast_to`, `Spread.lay` makes one visible group and one
  shadow-only group from the same transforms per occupied square. Pass optional
  `shadow_mesh` and/or `shadow_block` to cast shadows from a low-poly proxy in
  tighter spatial cells without splitting visible batches (works with both
  `cast_to < seen` and `cast_to == INF`, and preserves per-instance custom data
  when `shadow_mesh` is null). With the default casting range and no proxy options the visible mesh is the only
  group. Both shadow paths honor `from_dist`, with the allowance for their own cell size. Empty shadow ranges disable casting. Invalid visibility ranges and mismatched custom color counts return zero nodes. `slot_map` addresses visible instances only. Separate proxy cells copy the initial transforms and do not follow later changes to visible slots.


# Breakaway roadside fixtures

```gdscript
const Furniture := preload("res://addons/anka_world/roadside/furniture.gd")
var fixture := Furniture.new("lamp")
fixture.transform = site
add_child(fixture)
fixture.fracture.connect(impacts.fracture)
```

Use an unscaled transform at the ground contact, with +Y up. The lamp arm points towards −X. The chevron and bin face +Z. The fence spans X. Leave the root in place after adding. Fixtures occupy layer 16 and collide with masks 1 through 16 (bitmask 31). Include 16 in the vehicle mask. A single rigid body initially holds the entire fixture. Jolt transfers momentum before the mounting check. A tap reseats the fixture. A stronger blow frees it, emits one `fracture(at, surface, joules, count)` signal and sets `broken`. Splash damage can use `fixture.blast(world_point, radius, joules_at_one_metre)` or the world's existing Blow dispatcher. Use just one. The convenience method skips cover tests, samples one point per body and caps the speed change at 13 m/s.

Save `fixture.state()` as a Godot Variant after the physics step. On a fresh fixture of the same type at the same site, call `restore(data)` after adding it to the tree. Saves include local transforms and world velocities for the body and detached pieces. Restoration is silent. Short-lived chips and pending impacts are omitted.

| Kind | Reference dimensions | Dynamic bodies after release |
| --- | --- | --- |
| lamp | Shared [street lamp](../props/street_lamp.gd) survey defaults, 9.5 m high with a 2.3 m arm | 1, sheared base and pole move together |
| sign | [FHWA W1-8 conventional chevron](https://mutcd.fhwa.dot.gov/pdfs/11th_Editionr1/Chapter2cr1.pdf#page=4), 18 × 24 inches | 1, post and face |
| bin | [Rossignol KOROK 240 L](https://www.rossignol-re-pro.net/uploads/brochures/EN56620.pdf), 580 × 735 × 1070 mm, 200 mm wheels | 6, tub, lid and four loose items |
| fence | [Nominal 4 × 8 ft cedar fence](https://www.homedepot.com/b/Lumber-Composites-Fencing-Gates-Wood-Fencing-Wood-Fence-Panels/4-ft-x-8-ft/Cedar/Wood/N-5yc1vZc3pkZ1z0vir2Z1z19wkoZ1z26l87), rounded to 1.2 × 2.4 m | 14, two rails and twelve boards, plus a capped visual chip burst |

Dimensions only. Geometry uses the shared procedural mesh tools. Styling, loose contents, mounting heights, masses, thresholds, impact scattering and bounce are estimates. All fixtures use simplified collision surfaces. The bin contents ignore their own tub so they can escape its convex hull. Fence separation affects the whole panel. Poles can tumble and strike other objects but cannot bend. Released bodies sleep and persist until their parent is unloaded. Stream by district to bound cost.

Run `godot --headless --fixed-fps 60 --script tests/anka_furniture.gd`. This exercises low and high speed FreeChassis contacts on straight and rotated approaches, mass, blast range and momentum, and a binary save round trip. Two Godot 4.7.2 Linux cloud runs gave about 2.4–18.4 ms per new fixture including mesh generation and tree attachment, with substantial scheduling noise. No target-device timing or calibrated collision footage comparison yet.
