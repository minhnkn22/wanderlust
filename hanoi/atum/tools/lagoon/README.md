# Shores from outlines

`shores(path, [(outline, kind, land)], kinds)` cuts every lake into a shelf that goes down from the land inside its outline and a surface that knows how far each spot is from the shore
and how deep it is there. Nothing outside the outline changes, so a town whose ground ends at the outline needs no second cut. `addons/anka_world/lagoon/` shows it. The module's own
text names the arguments, and `tests/planting.py` uses it on an invented bay with an island, its mirror image and a ditch.

A narrow ditch squeezes the shelf to fit. The water's edge lies a few steps inside the mapped line: 1 to 3 m with a flat beach. Needs numpy, shapely and mapbox_earcut.

## Following a shelf

Use `strand(outline, row, start, end, above)` to fit a short run of posts or other
equipment beside a bank. It samples the same sloping profile as `shores`. Give it
two X,Z hints and a height in metres relative to the water. It finds the shorter
arc of that contour and returns a line plus its absolute elevation. The contour
has to cross a descending shelf. A split contour that would require a jump across
an inlet is an error. Keep separate entrances as separate runs.

Pass the line to [rail](../grounds/rails.py), with the ground sampler or a constant
height on that contour. Check the endpoints against the actual shore mesh in the
game. A triangulated bank only approximates an intermediate contour.
See `tests/shores.py` for both a level bank and a sloping path.
