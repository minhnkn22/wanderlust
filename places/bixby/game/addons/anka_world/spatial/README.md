# Neighbours and sight

`grid.gd` indexes things without physics bodies. Coordinates are world metres.
A sound source is a point, a building on a map can cover many cells.

```gdscript
const Grid := preload("res://addons/anka_world/spatial/grid.gd")
var grid := Grid.new(8.0)
grid.put(7, emitter.global_position)
grid.put(8, bounds.position, bounds.size)  # AABB
for i in grid.in_radius(listener, 12.0):
    update_sound(grid.hits[i])
```

Call `put` again after movement and `erase(id)` on removal. IDs are unique
integers. `near(at, half_width)` uses a square and `in_radius(at, radius)`
a disk. Both include the boundary and ignore Y. Check storeys separately.
Each call returns a count. Only that prefix of `hits` is valid, unordered,
until the next query. Do not alter the buffer, nest queries or share across threads.

Queries scan covered cells and their entries. A visit stamp suppresses duplicates.
The result array grows at insertion to peak population. Queries allocate no
result or scratch containers. Storage scales with cell memberships. A move across
cell boundaries removes the old memberships by scanning their buckets. Use cells
near the common search radius and avoid huge boxes or world-sized searches.

## Hidden arrivals and usable targets

```gdscript
const Sight := preload("res://addons/anka_world/spatial/sight.gd")
var sight := Sight.new(first_hit)
sight.closed = closed_room_at
sight.perch = platform_at
if sight.can_spawn_at(feet, candidate, camera, minimum_metres):
    place_actor(candidate)
if sight.can_reach(eye, chest, handle, arm_length, door_body, handle_shape):
    offer_use()
```

`first_hit(from, to)` returns the result of a Godot 3D physics ray, excluding
the observer. Run it during physics processing. Supply a camera in the tree.
`closed(point)` tests live sealed room volumes. `perch(feet)` returns a stable
string for an isolated raised platform or `""` on normal ground. Omit callbacks
only in worlds without those features. A shared perch always blocks an arrival.
Set `perch_distance`, `room_distance` and `chest_height` to fit the actors.
Defaults of 60, 50 and 1.3 m are tuning estimates.

After distance and volume checks, a chest point in the camera frustum costs
one ray. A reachable aim point must be within range from the chest and clear
from eye or chest, at most two rays. Supply both body and exact physics shape
index to accept an intercept by the target itself. Omitting them requires a
clear ray. A chest sample can miss a visible head. Check navigation, occupancy
and body clearance separately. See `tests/anka_spatial.gd` for moving beacons,
footprints, arrivals and a shared collider under Jolt.

On an Apple M2 with Godot 4.7.2 headless, four alternating pairs of 512 disk
queries over 4,096 uniform points took 3.9–5.5 ms indexed and 82.6–103.8 ms
scanning. Both counted 1,552 hits. Seed 802, square 512 m across, 8 m cells
and radius, Y zero, build excluded. The lab was busy. These are batch times,
not a frame budget.
