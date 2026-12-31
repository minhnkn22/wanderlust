# Window glass

`pane.gd` extends [Breakable](README.md). It reuses the star pattern counted on the two reference photographs listed in `patterns.gd`, the convex cell cutter, joint graph and Jolt bodies. Skin, edge finish, cross fractures, spin, the thickness of 6 mm and energy thresholds are estimates for play. Glass density comes from `matter.json`. Annealed glass is the default. Set `glazing` before the first hit to choose another response.

```gdscript
const Pane := preload("res://addons/anka_world/breaking/pane.gd")
var pane := Pane.new(Vector2(2.6, 1.9), 42)
pane.position = sill_centre # local X across the opening, Y up, Z towards the street
add_child(pane)
var at := pane.to_global(Vector3(-0.27, 1.1, 0))
pane.strike(at, -pane.global_basis.z, 25.0)
# After the first fracture, another hit through the same opening
pane.strike(at, -pane.global_basis.z, 500.0)
```

For annealed glass, hits at or above `crack_energy` (8 J by default) contribute to damage. The first of these cuts the glass around that contact. The whole sheet continues to stop a ray across the seams. Once accumulated energy reaches `release_energy` (95 J), the frame loses the glass. Large hits can do both at once. Removing support also releases the pane. A fraction of the final impact drives the shards, with less speed farther from the blow. Direction comes from the strike or blast source. `broke` reports zero loose pieces for a held crack and the number released on shatter. The inherited `struck` applies Breakable's factors for cars and blunt hits first.

Leave `threaded` true in play. The first cut runs on a worker and can arrive several frames later. At most one completed threaded sheet joins the physics world per tick. A waiting annealed pane normally retains its blocker. The six-pane regression checks this limit and eventual release. With `threaded = false` the cut is synchronous, useful for fixed-tick recordings. A standalone sheet uses up to 44 pieces. The shared global limit in `chunk.gd` can retire older loose shards. On the cloud Linux machine the 43-piece, 2.6 × 1.9 m synchronous cut took about 21–83 ms under varying concurrent load, excluding the subsequent release. One capture measured 74.1 kg combined mass and 162.5 J translation just after a 500 J hit. Target hardware remains unmeasured.

## Glazing choices

| `pane.glazing` | First failure | Release |
| --- | --- | --- |
| `Pane.Glazing.ANNEALED` | Radial cracks from 8 J | 95 J accumulated |
| `Pane.Glazing.TEMPERED` | Compact fragments and a brief glint spray | 36 J in one blow |
| `Pane.Glazing.LAMINATED` | Radial cracks from 8 J, held by film | At 380 J cumulative work the film tears into connected groups |

These are estimated thresholds for gameplay in a 6 mm proxy sheet. Adjust `crack_energy` and `release_energy` after choosing the type. A tempered piece represents a patch of granules. The laminate groups neighbouring fragments by four strips across the pane and gives the remaining joints stronger adhesion. It does not simulate stretched polymer, delamination or a torn flap attached to the frame. The first cut determines fragment geometry for later hits.

For tempered and laminated panes a blow sufficient by itself to release a sheet disables its collision layer and mask immediately while a worker prepares the loose pieces. A held pane keeps its full collision shape. Set `immediate_opening = true` for the same release behavior and fine spray on annealed windows in driving lines. Each released piece regains its configured layers. The fine spray uses a single visual MultiMesh and shares the same ten-burst ceiling as concrete and wood chips. [Volition's glass article](https://media.gdcvault.com/GD_Mag_Archives/GDM_October_2010.pdf#page=19) served as a reference for separating physical and visual fragments.

## Flat geometry and cost

`Cells.sheet` clips the front polygon once in XY, tracking the neighbouring cell on each incoming edge. It extrudes that polygon to the original thickness. A non-planar set of sites, a repeated site or a degenerate edge falls back to the general convex clipper. The test checks volume, reciprocal internal faces and centroids against the general cut across 40 seeds.

On the shared Linux cloud machine with Godot 4.7.2, the 40 paired geometry calls in `tests/anka_materials7.gd` alternated general and planar order. Median times over two successful runs were 14.6–15.4 ms for the general cut and 3.9–4.2 ms for the planar cut. These exclude mesh construction, bodies and rendering.

A separate synchronous 4.76 × 2.94 m sash check alternated builds in 6, 7, 7, 6 order. Each pass used seeds 346–371 with two warmups, a 380 J hit at local (−1.3, 0.58, 0) and a maximum of 40 cells. Median strike calls including the split took 25.9–37.5 ms on revision `1b96643` and 14.9–15.2 ms with these changes. Subsequent body assembly cost another 5.0–6.3 ms and 5.0–5.2 ms respectively. Compact neighbouring chips under 135 mm in diagonal length share a body in the shop sash. The 40 cells used a median of 28.5 bodies across 24 seeds. The seed 346 test retained all 209.9 kg in 30 bodies. Costs vary with scheduling and can exceed one 60 Hz interval. Rendering and the target computer remain unmeasured.

## Town use

Use `Solid.take(town)` before `Ruins.take(town, solid)`. Enable `fronts.breaks` before `fronts.setup()` and assign `ruins.fronts = fronts`. Keep the wall and roof triangles in the town for collision. Ruins listens on section bodies that have no other blow receiver. A hit on the drawn glass opens that bay and forwards the blow to the pane. A nearby blast can open the closest exposed glazed bay within 6 m even when the wall stays intact. Existing open bays and the bays breached by the blast also react. For performance only the bay facing the blast on each wall is considered for this extra opening, with a maximum of one extra room per blast.

Town windows use up to 24 bodies each. The cost of opening a bay is additional. A window can still be too high or small to enter. Save data does not store the condition of individual windows.

Run `godot --headless --fixed-fps 60 --script tests/anka_panes.gd` for a standing and rotated sheet, impact, clearance, blast and body cap. Append `-- WORK/dressed WORK/town_right WORK/town_left` after the town and fronts fixtures have been built to exercise ray hits on two whole facades and a blast below masonry strength.
