# Automotive glass

Set `car.layered_glass = true` before `car.wear(wreck)`. Give the car to
`FreeChassis.take()` after that if it is moving under rigid-body physics.
The default is off. For a separate fleet implementation already listening
to `wreck.broke`, choose a single debris emitter. The street fleet still
uses its own emitter with the option off.

The same glass finish can cover a windshield, sunroof and side windows.
`Wreck.shape_of()` supplies their separate bounds and normals. Contact
points and crack lengths stay in the original body coordinates of
`Wreck.state()`. Each star belongs to one laminated pane and is projected
along that pane before the material bends. The new glass follows the main
crush field without the sheet metal's fine wrinkles. A blast can split
the laminate while leaving the film attached. A direct hit can extend a
star or start another. Frame strain uses the existing box corners, moved
just inside the seal for drawing. No additional collision impulse is applied.

A live tempered break samples the triangles of that particular window in
the detailed model, weighted by area. Chips follow the door transform
and lower with the window. Fragments below the belt stay hidden. Each cloud
takes the carrier's velocity at the pane centre, including rotation. Without
a carrier it takes the car's signed forward speed. The existing ballistic
shader handles gravity, spin and skid. `car.move()` or `FreeChassis`
advances that clock. Repair removes clouds. Reload restores broken openings
and stars without replaying the spray.

Read `car.glazing.stars` and `car.glazing.broken_count` for the current
number of retained crack origins and missing tempered panes.
`car.glazing.bursts` counts live sprays since the last repair or load.
`car.wear(null)` removes the helper.

## Evidence and cost

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_glass10.gd`.
Append `-- timing` for the cost comparison. To verify actual multimesh
positions and velocity, use `--rendering-method gl_compatibility` on a
display in place of `--headless` and append `-- gpu`. The dummy renderer
discards those buffers. Godot 4.7.2 passed both checks, including all 29
tempered panes across three bodies, a lowered window, a blunt strike,
a frontal crush, a blast, reload and repair. Checks failed against 9.0
and with the old volume-based lamp priority restored. Nine flat Defender
windows lost their slots to lamps with that fault.

The following headless wall times cover a pair of synthetic strikes,
860 J at the windscreen followed by 400 J at a front side pane.
The timer starts after `wear()`. It includes sampling and draw setup,
excluding preparation and GPU draw time. Each cell spans the medians of
three runs of 16 pairs after two warm-ups. Tests alternated versions
on the same shared Linux worker. Both columns enable layered glass.

| Body | Read mesh on contact | Prepare at attachment | Visible chip groups in side strike |
| --- | --- | --- | --- |
| Model Y | 2.38–2.62 ms | 1.93–1.94 ms | 570 |
| Defender 110 | 1.47–1.61 ms | 1.17–1.46 ms | 449 |
| S90 | 1.76–1.78 ms | 1.34–1.48 ms | 401 |

The optimized path keeps original triangles and cumulative areas in
mesh metadata keyed by the pane box. Preparation moves mesh readback
and filtering to the first attachment. The cost recurs if a different
mesh replaces a finish. Packed sampling data uses about 40 bytes per
triangle for the lifetime of the mesh. The stock meshes are immutable.
Replace a modified mesh or remove its `_anka_tempered_surfaces` metadata
after an in-place edit. Opening angles, deformed positions, carrier
velocities and poses are evaluated on the actual strike. The older
glass path without the new chips or stars remains cheaper.

## Limits

* The existing thresholds in `wreck.gd` use the frontal and side crash
  observations listed in [SOURCES.md](../../../SOURCES.md). Crack width,
  branch density, blast star radius, ejection speed, agglomerate size and
  glints are visual estimates. The simulated patterns have no matched
  high-speed camera validation.
* A pane still has its original damage box while lowered. Only the exposed
  part emits fragments. The material has eight retained origins and sixteen
  missing regions per car. Tempered glass gets priority over lamp covers.
* Clouds use one draw each and at most 700 visible groups per pane. The
  newest ten clouds stay with a car until repair or removal. They use a
  single flat landing height from a downward layer 1 ray or car height
  without a hit. They do not collide with other bodies, puncture tyres or
  account for lost mass. The film does not tear free.
