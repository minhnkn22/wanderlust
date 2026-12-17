# Street gardens

Run `node lab/lotGardens.mjs` on Node 24. The check covers every mapped
block, reverses input order, then moves and rotates an unrelated sloping
street, reverses its building footprint and applies a no-build mask.
It samples soil clearances every 50 cm and exercises both levels of
geometry detail. It also excludes every mapped café lot for this fixture.

| District | Beds | Paved approaches | Trees |
| --- | ---: | ---: | ---: |
| Oxnard | 28 | 29 | 15 |
| Lompoc | 428 | 144 | 269 |
| Guadalupe | 136 | 65 | 81 |
| Pismo | 92 | 54 | 65 |
| Santa Cruz | 167 | 200 | 86 |
| Total | 851 | 492 | 516 |

## Placement

The street graph supplies the grade. U follows the edge from its start,
V runs perpendicular from the curb toward the building. Heights are
metres above deck. The frontage plan supplies the door and porch axes.
The planner reserves the first 3.5 m from the curb and at least 1.34 m
either side of door centres for access, widening the gap at porches.
The nearest frontage gets first choice across cell boundaries. Larger
unclaimed gaps can take spaced tree beds after a second clearance test.
Pass a stable Set of occupied lot IDs to reserve bespoke entrances.

Buildings and streets use the existing footprint and road packs. The
beds, plant varieties, finishes, walkways and assumed driveway spaces
are inferred details. Exact private gardens and driveway locations have
not been surveyed. The scene adds no gates, collision bodies, doors,
navigation targets, textures, downloads or persistent state.

## Cost and review

The entire fixture emits 168,057 triangles for borders, paving, soil
and plant details at full quality. Economy skips flower spikes, grasses
and folded agaves and emits 43,012 solid triangles. Figures exclude the
existing chaparral atlas renderer, called 9,318 times to place vegetation
at full detail, and shadow passes. Only nearby cells request these
features. Each populated cell adds at most one solid batch and one
vegetation batch. The canopy uses the shared 95–139 m fade. The local
origin keeps narrow seams stable far from the route origin.

Compare the same oblique views at both detail levels around a sloping
residential street and a retail entrance. Look for floating borders,
steps at the sidewalk, foliage through porches and blocked entrances.
The automated check covers coordinates and geometry. Lighting, visual
alignment and frame timing need the browser pass.
