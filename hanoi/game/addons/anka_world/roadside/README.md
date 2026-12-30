# roadside

What stands along streets, on beaches and in parks, out of numbers. Every maker in `kit.gd` takes a style over its defaults and returns one mesh of one surface, so that a
whole town's lamps are a handful of draws with a MultiMesh and `ware.gdshader`. The origin is on the ground and +Z faces the street or the user.

| File | Makes |
| --- | --- |
| `kit.gd` | `lamp` `signal_post` `post` `shelter` `bin` `charger` `bollard` `planter` `booth` `lift_gate` `lounger` `parasol` `railing` `fence` `hoop` `goal` `net_posts` `play_tower` `swings` `cable_pole` `cables` `manhole` `drain` `pit` `tub` `lamp_arm`, for depots and building sites `open_roof` (with `open_roof_posts` for what stops wheels) `crane` `hoarding` `cabin`, and `pane` for plates and nets |
| `trade.gd` | What people sit on, eat at and sell from (`stool` `chair` `table` `cart` `stand` `heap` `crates` `easel`), and what hangs on walls: `downpipe` `spout` `gutter` `meters` `step` `gate` `creeper` |
| `grounds.gd` | The edge of a school, a temple and the like (`bay` `pier` `gate`), `porch` `flagpole` `rack` `stakes`, its name in letters and its court, out of what [tools/grounds](../../../tools/grounds/README.md) has planned. `furnish()` makes the edge stop people and cars |
| `goods.gdshader` | Pictures on trays and menu boards: one of many below each other, chosen by each copy |
| `gather.gd` | Many small things of many kinds near the eye, melted by squares into two draws. For what is seen from 75 m. Use `spread.gd` for what is seen from afar |
| `spread.gd` | One thing in many places, in squares of the town: a MultiMesh each, gone beyond the distance that it is seen from |
| `courts.gd` | Tennis, badminton, pickleball, volleyball, basketball (half of it where only half fits), football, table tennis and playgrounds, with lines to the games' rules |
| `lamps.gd`, `pool.gdshader` | Night light of any number of lamps: real lights without shadows for the nearest, a pool on the ground for the rest |
| `../lamplight.gdshaderinc`, `star.gdshader` | The same lamps on walls, trees and furniture from a map of the town (`lamps.reach(materials)`), and their heads as points that stay a pixel wide from kilometres away |
| `plate.gdshader` | Signs and names out of one picture, one draw for a block of the town. The back is bare metal |
| `mesh_fence.gdshader` | Wire mesh and nets that turn into a veil with distance |
| `signal.gdshader` | Lamps of traffic lights, by the clock until `phase` is given from `streets/traffic.gd` |

`COLOR.a` of a mesh is its roughness, below 0.3 bare metal, zero the glass of a lamp. Benches are in `props/bench.gd`.

**Limits.** All proportions are defaults that nobody measured: photograph the real lamp and give its numbers. The pools of far lamps ignore the colour of the ground and shine
through what stands on it. The map of lamplight knows no shadow: a wall is lit on its dark side too.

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
  shadow-only group from the same transforms per occupied square. The shorter
  range saves distant shadow work at the cost of the extra group nearby. Both
  ranges include the usual allowance for distance to the square's centre.
  Leaving the argument out keeps the single group.
