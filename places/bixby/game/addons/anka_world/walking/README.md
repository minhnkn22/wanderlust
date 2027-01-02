# walking

A body on foot in rooms or outdoors: keys and sticks, a tap on the floor that finds its own way, walls to slide along, doors
that may be shut, steps, and an eye that moves with the feet. It reads no input and draws nothing.

```gdscript
const Ground := preload("res://addons/anka_world/walking/ground.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
var walker := Walker.new()

func _ready():
	var ground := Ground.new()
	ground.floors = [{"min_x": 0.0, "max_x": 4.0, "min_z": 0.0, "max_z": 3.0, "y": 0.0}]
	ground.blocks = blocks        # name -> {at, size, kind, rotation}, the dictionary that handling.gd moves too
	walker.setup(ground, grid, {"front door": func(): return door_is_shut})
	walker.way.finished.connect(func(result): print(result))    # "arrived", "blocked" or "door"
	walker.place(Vector3(1, 0, 1))

func _process(dt):
	if walker.way.active() and not looking_around: yaw = walker.face(yaw, dt)
	walker.step(dt, Vector2(right, forward), yaw, 1.25)          # metres a second
	camera.position = walker.eye(yaw)

func _on_floor_tapped(point): walker.go(point)                    # false: nobody can stand there
```

A floor may carry a `rotation` too, in radians about Y round its own middle, for a house that does not stand on the compass. Give the same angle to `walk_grid`. The bounds in both are those before the turn.

Metres, Y up, and yaw 0 looks along -Z. All of it lives in the space of one node, which may stand anywhere. Within it, keep a storey less than
1000 m from the origin: farther out, a number is coarser than a tenth of a millimetre.

## Without a grid

`footpath.gd` finds a way over any ground that answers for feet ([underfoot.gd](../underfoot.gd), `FEET`): a whole town, a house whose doors move, a cliff path. It asks `opens()` as it goes and stops after the microseconds that you give it, so a long way takes some frames and never one long one.

```gdscript
var path := Footpath.new()
path.seek(town.footing, walker.body, door)
func _process(dt):
	if path.step(1500): arrows.lay(path.way, walker.body, town.footing)
	var on := Footpath.along(path.way, walker.body)      # {left, off, to}: metres to go, metres beside it, and where to walk now
	if on: walker.step(dt, Vector2(0, 1), atan2(walker.body.x - on.to.x, walker.body.z - on.to.z), 1.4)
```

It looks at places 45 cm apart, prefers 30 cm of room beside the body, and takes 18 if there is no such way. `whole` is false when it did not get there. Then `way` leads to the nearest place found: walk on and ask again from there. `near` is how close will do for a goal inside something, such as a chair. It knows nothing of traffic. Over 100 m ask for the places in between yourself, such as the front door and the gate. A game that has the grid keeps `wayfinder.gd`, which knows about doors that are shut.

`arrows.gd` lays arrowheads on that way, from 1.5 to 24 m ahead, which stay where they are while somebody walks over them, and with `mark(at)` a turning one over the goal. One draw call each. `tests/anka_footpath.gd` walks two storeys with a stair, and a stepped yard with a wall that stands askew, far from the origin.

## The grid

`go()` needs a grid. Without one `go()` returns false and the rest works. `tools/walking` makes it with numpy:

```python
from tools.walking import walk_grid      # from the root of this repository

grid = walk_grid(
    floors=[dict(id="hall", min=[0, 0], max=[4, 3], y=0)],
    blocks=[dict(id="front door", at=[2, 1, 1.5], size=[0.04, 2, 0.9], rotation=0.0)],
    moving=["front door"], start=(1, 1), radius=0.184, step=0.2, cell=0.05,
)                                        # plain lists and numbers: save it as JSON
```

It must be made from the floors and blocks that the player has. `moving` names the blocks that move: the player draws them
over the grid where they stand. Radius and step height of the walker come from the grid. A cell counts only if somebody can
get there from `start`, which must be a point where somebody can stand. `setup()` sets radius and step height, so change them after it.

## Files

| File | Does |
| --- | --- |
| `walker.gd` | The body. `place()`, `step()`, `go()`, `stop()`, `face()`, `eye()` |
| `wayfinder.gd` | The way to a point, for a host that moves its own body |
| `ground.gd` | Floors, blocks and optional triangle meshes (`add_mesh`, `add_node`, `surface_at`, `sole_at`). Both `floors` and `blocks` may be the host's own arrays and dictionaries. Any other ground may stand in for it that answers to `FEET` in [underfoot.gd](../underfoot.gd), and to `WAY` for walking to a point |
| `surface.gd` | Triangle-mesh footing (`TriangleMesh` C++ BVH) backing `ground.gd`: height, normal and surface kind under a point from one or many meshes |
| `stride.gd` | Momentum, gait, turning and the jump, from Wanderlust. `walker.jump()` starts one, `lift` and `vertical` are its height and rate |
| `plant.gd` | Shoes of an animated body on uneven ground, by bending the knees |
| `vault.gd` | A throw from one place to stand to another: over a rail, onto a roof and down |
| `climb.gd` | Climbing ledges, walls, ladders (any rung spacing & lean), pipes and ropes over `ground.gd` and/or 3D physics, driving `people/controller.gd` via `person.seat` |
| `near.gd` | The walls round about out of thousands, gathered anew when somebody has moved or a quarter of a second has gone, and what a line meets: a wall, or the ground from above. Used by climbing, ropes, bows and horses |
| `rope.gd` | Grappling-hook throw (whirl, fly, bite) and anchored/free-hanging ropes with catenary sag from length, pendulum swing and mid-span obstacle checks |

## What it takes care of

- A tap means the nearest place to stand within 0.4 m, on the same floor. It may lie beside a table (`kind` "furniture"), never behind a
  `wall`, `door`, `slider`, `window`, `fixed glass` or `rail`. A block without a kind is a wall.
- The way keeps 5 cm more than the body needs where there is room. If a leaf moves into it, it is planned again. While a leaf
  moves, a search waits and no way is given up. Held up by something else, it tries once more and then says `"blocked"`.
- `"door"` means that the way would be free if the leaves whose function returns true were open. `way.closed_door` names the first one on it.
- The search ends its share of a frame after 6 ms or 2,500 cells, and gives up after 40,000 (`frame_usec`, `per_frame`, `limit`).
- Every step is tested along its whole length, against every block as it stands now. Frames longer than 66 ms are cut to that.
- No crack in the floor and no kerb is too thin to count, at any frame rate.
- Someone who stands inside a block, because it was put there, can leave it on their side but neither go deeper nor through it.
- An edge up to `step` high is taken at once by the feet and in several frames by the eye. A higher one is a wall, also downward.

## Ground from meshes (`surface.gd` via `ground.gd`)

To walk on stairs, ramps, beaches, rocks or any rendered scenery without maintaining a second ground definition, add meshes or `Node3D` subtrees directly to `Ground`:

```gdscript
var ground := Ground.new()
ground.floors = [{"min_x": 0.0, "max_x": 4.0, "min_z": 0.0, "max_z": 4.0, "y": 0.0, "kind": "tile"}]
ground.add_node(building, func(_mi, _surf, mat): return mat.resource_name if mat else "")
ground.add_mesh(beach_mesh, Transform3D.IDENTITY, "sand")

var hit := ground.surface_at(feet)   # {ok, y, normal, kind, id} from BOTH floors and meshes
var sole := ground.sole_at(feet, forward, 0.10)  # bridges narrow expansion joints & stair nosings
```

- `floor_height_at(p)`, `level(from, to, step)`, `walker.gd` and `plant.gd` automatically query the unified ground (rectangle `floors` plus registered meshes). When no meshes are added, `ground.meshes` stays `null` and existing rectangle-only callers take the unchanged fast path.
- `add_mesh` / `add_node` filters faces by outward world normal (`min_up := 0.55`, ~56.6° max slope; skips vertical risers, walls and undersides unless `double_sided = true`), skips transparent surfaces by default (`skip_transparent = true`, e.g. glass canopies), and tags each face with a `kind` string via `kind_of`.
- `sample(p, climb, drop)` searches downward from `p.y + climb` to `p.y - drop` so multi-storey stairs, landings and bridges disambiguate cleanly by `p.y`. `move_mesh(id, xform)` updates moving platforms in O(1) without rebuilding `TriangleMesh`.
- **Why `TriangleMesh`:** benchmarked on this host in Godot 4.7.2 on 20,000 triangles (200 foot queries/frame = 100 people × 2 feet):
  - Raw `TriangleMesh.intersect_segment` / `intersect_ray` (C++ BVH, quiet host): **0.42–0.45 ms** median (2.10–2.23 µs/query), 14.1 ms build.
  - Chunked 16 m `TriangleMesh` tiles: 0.51 ms median, 46.5 ms build.
  - XZ-bucketed `Geometry3D.ray_intersects_triangle` (2 m cells, height only): 1.00 ms quiet / 1.47–1.63 ms under shared-host load (5.0–8.1 µs/query), 28–52 ms build.
  - XZ-bucketed GDScript 2D barycentric: 2.31 ms median (11.55 µs/query).
  - Final `Ground` + `Surface` (`TriangleMesh` with `_Entry`, returning height + normal + per-face kind + multi-storey + 20 overlapping slab meshes): **1.60–1.82 ms** median (min **1.13 ms**, 8.0–9.1 µs/foot) under shared-host load, 26–32 ms build; legacy rectangle-only `Ground` stays unchanged at 0.71–1.05 ms median with zero `Surface` allocation.
  `surface.gd` builds one Godot `TriangleMesh` per registered mesh (storing per-face `kind` indices only when a mesh has multiple kinds) and adds a 16 m XZ coarse grid over mesh AABBs when more than four meshes are registered. Verified by `tests/anka_footing.gd` (273 checks, `skipped=0`, 8/8 hand-injected faults caught).
- **When physics rays (`PhysicsDirectSpaceState3D.intersect_ray`) are the better choice:**
  - When walkers stand on dynamic `RigidBody3D` / `CharacterBody3D` / articulated props or destructible debris that move or change shape every physics tick inside `PhysicsServer3D`.
  - When collision layers/masks must dynamically include or exclude transient bodies, triggers, or gameplay volumes already managed by the physics engine.
  - For a single player character inside an already-active physics tick where colliders already match rendered geometry.
  Use `ground.gd` + `surface.gd` when querying two feet of dozens or hundreds of walkers per frame, when running in `_process` or headless tests without a physics world, or when soles must match rendered meshes (slabs, kerbs, stairs, beaches) directly without duplicating them as static physics shapes.

## Climbing, ladders, pipes and ropes (`climb.gd`, `rope.gd`)

`Climb` finds holds from declared climbs (`add_climb`), `walking/ground.gd` `blocks`, and/or Godot 3D physics (`space`), drives any `people/controller.gd` via `person.seat` so hands and feet meet the edge, rung, pipe or live rope, and takes plain numeric inputs (no key names, no absolute heights). `vault.gd` stays for low jumps and vaults.

```gdscript
const Climb := preload("res://addons/anka_world/walking/climb.gd")
const Rope := preload("res://addons/anka_world/walking/rope.gd")

var climb := Climb.new(person, ground)
climb.add_collision_exception_with(player_body)
climb.add_climb({"kind": "ladder", "id": "house_lad", "at": base, "height": 3.8, "normal": Vector3.BACK, "rung_spacing": 0.29, "lean": 0.1})

var found := climb.find_hold(person.global_position, forward) # {ok, reason, hold}; refusals name why
if found.ok: climb.start(found.hold, person.global_position, yaw, velocity)
# Each tick: climb_y [-1, 1], strafe_x [-1, 1], fast [0, 1]
climb.step(dt, climb_y, strafe_x, fast)
# Cancel halfway without jumping: climb.cancel() or climb.drop()
```

- **Refusals and preconditions.** `find_hold()` and `start()` return why a climb was refused (`"busy"`, `"no_hold"`, `"too_high"`, `"too_low"`, `"too_far"`, `"too_steep"`, `"blocked_overhead"`, `"no_room"`, `"wall_in_way"`, `"low_stamina"`, `"occupied"`, `"cooldown"`, `"forbidden"`, `"no_ceiling_room"`, `"rope_obstructed"`, or any string returned by `can_climb`). Supply `allow_hold` to forbid specific surfaces (such as watchtower legs) and share one `registry` dictionary across climbers so two people never share a ladder's rungs.
- **Prompts.** `find_hold()` sends `refused` for each refusal. Ask with `{"quiet": true}` when you ask in every picture.
- **Low walls.** Where the floor is within reach of the feet they stand on it, bend to the edge and push up. Under about 1 m `vault.gd` is the quicker way over.
- **One clock.** Holds that are kept free for a while (`set_cooldown`) go by the computer's clock for all who share a `registry`; a game that pauses or hurries time sets `climb.now`.
- **Ladders, pipes and ledges.** Ladders accept any `rung_spacing` and `lean`, support top and bottom entry, pull up cleanly at the top onto a re-verified landing, and settle all four limbs onto exact rungs when paused. Low-headroom ledges (`1.15–1.78 m`) set `ended_crouched = true`. Cancelling `PULL_UP` or `CLIMB_DOWN` reverses smoothly without a jump; `drop()` pushes clear of the wall and falls safely to the floor below.
- **Ropes (`rope.gd`).** `Rope.find_anchor()` searches up (checking overhead room to whirl the hook, eaves, and full rope/shoulder clearance) or down over an edge. `rope.throw(anchor, hand_pos)` runs `WHIRLING -> FLYING -> ANCHORED`; `rope.attach(top, bottom, length_m, outward, land, free_hang)` attaches a fixed or free-swinging cliff rope whose sag follows `sqrt(3/8 * (L^2 - d^2))`. `rope.verify_clear()` checks every interior polyline segment against walls.
- **Cost (Apple M2, Godot 4.7.2 headless, 6 alternating turns):** `Climb` shimmy 9.7–11.0 µs/step (1 wall) and 14–20 µs/step with 4,001 walls (92.6–112.6 before `near.gd`) in `ground.blocks` (spatial near-cache within 18 m; 9,481 µs without cache); ladder climb + `people/controller.gd` skeleton pose 81.3–127.9 µs/step; swinging `Rope` + 3D tube mesh rebuild 45.7–48.0 µs/step.
- **Limits:** Ledge shimmy assumes a planar wall segment (no rounded corners); `Rope` renders a procedural 4-sided tube and iron 3-claw hook (replace or hide via `show_hook = false` for bespoke meshes); mid-air rope-to-rope transfers and camera framing stay in the game. Verified in `tests/anka_climbing.gd` (417 checks across stone courtyard and `-400 m` / `+2000 m` physics cliffs at 20, 60 and 144 Hz; worst rung hand/foot 10.25/0.00 mm, ledge hand 0.54 mm, rope hand 0.75 mm).

## Costs and limits

- Storeys: a floor or a block with `low` and `high` counts only for feet between those heights, so a room may lie over another and a flight of single steps joins them (`Ground.STOREYS`; `tests/anka_walking.gd` climbs to an invented flat over a shop). Without them floors are level rectangles that do not lie above each other. No ramps. `wayfinder.gd` still sees one storey: it finds ways on the floors it is given, so give it those of the storey somebody stands on.
- Blocks stop a walker at any height. What hangs above a head goes into `ground.overheads`, in the same form: the wall over a door, a beam. Nobody runs into it, and the eye of `camera/` stays out of it.
- Each step looks at every block: 0.1 ms with 100 of them on an M2, 0.9 ms with 1,000. With 10,000 it takes 9 ms, so pass only the near ones.
- Two rooms of 7 x 3 m in 5 cm cells are 14 KB as JSON, a yard of 15 x 12 m in 10 cm cells 30 KB.
- A cell takes about 6 microseconds to search on an M2. The way across a home is found within a few frames.
  The clock is read every 8 cells, and smoothing the way comes on top: the slowest frame measured was 8 ms, in a hall of 36 floors.
- Searching for a way that does not exist takes twice as long, because it is repeated without the shut doors to name one.
- A leaf that never stops moving, such as a fan, is waited for for ever. Leave it out of `moving` and out of the blocks.

`tests/walking.py` compares the grid cell by cell with a walker written separately. `tests/anka_walking.gd` walks two unlike places at
uneven frame rates and fails if the body is ever inside a block. Both then go through 30 random worlds with steps, cracks, turned blocks and
doors that swing during the walk.

## Provenance

`stride.gd` was written for Wanderlust. The rest of the walker was written for Mirasa's homes in December 2026. `climb.gd` and `rope.gd` were generalised from Veil `main` (`b904774bf96641cd735c638a4bce5ddfb75e11d7`: `game/player/player.gd` mantle/ladder/rope, `game/player/rope.gd`, `game/watch/climbs.gd`, `people/person.gd` rung alignment), adding ledge hanging/shimmying, arbitrary rung spacing, `ground.blocks` spatial caching, collision exceptions, arbitrary elevations, catenary sag, and bone-accurate `person.seat` contacts.
