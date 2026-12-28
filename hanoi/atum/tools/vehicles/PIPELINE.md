# Vehicle production protocol

Start by deciding where the player can see it. A silhouette at 40 m, a car parked at the kerb and
the view from the driver's seat each need different evidence. Agree on two or three in-game review
views and the triangle and memory limits before detailing the asset.

| Use | Start with | What needs individual work |
| --- | --- | --- |
| Proportion study | A profile JSON and a side photograph | Hub centres, overhangs, sections and evidence notes |
| Traffic, no cabin | A suitable rights-cleared model and [adopt.py](README.md) | Check licence, scale, pivots, materials and lights, then make both distance copies |
| Drivable car | A layout, published specifications and calibrated photographs | Fit the shell, apertures, trim, lamps and interior. Test the parts people see or operate |
| Different architecture | The shared survey, mesh, export and inspection tools | Write its own running gear. A motorcycle, trailer or third axle needs a different layout |

Use existing data first. The layout and preview stages use local Python. No paid asset, network call
or hosted renderer is needed. A layout takes seconds including imports. The production model can take
days of survey and authoring. Only bake after the unlit model passes.

### Stop at the first failed check

| Stage | What to keep | Move on when |
| --- | --- | --- |
| Layout | Source list, profile, tyre specification, layout GLB | Scale, hubs, wheel envelope and ride height agree with measurements |
| Fit | Solved views, traces, full-size design mesh in the private cache, fit report | Measured contours pass the model's declared limits, the major lines read correctly and exclusions have reasons |
| Preview | Unlit body, cabin if needed, report with design and packed samples | No blocked glazing or lights, unacceptable steps, shading kinks or intersections in tested areas |
| Release | Lit game files, distance copies, report with hashes, triangles and timings | Exported surfaces still pass, budgets hold and moving parts work |
| Place review | Matched views, motion check, device timings and known gaps | Owner accepts the benchmark before another model takes the same treatment |

Use the smallest stage that answers the current question. Record human review separately. The runner
checks geometry and file integrity. It cannot judge likeness, source permissions or frame rate.

## 1. Fix scale and provenance

Record maker, source address, access date, hash, terms and permitted uses for each reference. Keep
reference-only images outside Git, game builds and review packs. Separate published dimensions,
photo measurements, estimates and unmodelled parts. Use a single model year, trim and wheel option.

Run from the Atum World root with Python 3.11+, NumPy, SciPy, Shapely 2, mapbox-earcut and meshoptimizer.
For measured builds add Pillow and OpenCV. For release install a C compiler and Blender with Cycles.
Use one private work directory per checkout and builder. It may contain pickled intermediate meshes.
Use only trusted recipes and locally created intermediates.

```sh
recipe=recipes/cars/vinfast_vf7
work=/tmp/vehicle-review
python3 -m tools.vehicles.build "$recipe" "$work" layout
```

Open `$work/layout/vinfast_vf7/index.html` locally. It works offline. Change the study name and ID,
replace the dimensions, tyre and evidence notes. Add a near side-on photograph with the front on the
left. Click the front then rear hub to register scale and tilt. A two-point alignment cannot remove
perspective or establish width. Use other views or a specification for widths. Drag the dots, add
sections where the profile changes slope and type precise values. Save the profile. The image stays
in memory, outside the JSON.

```sh
python3 -m tools.vehicles.build /path/to/next-profile.json "$work" layout
```

Inspect `layout.glb` in a glTF viewer and read `metrics.json` for the pivots and inner wheel housing limit.
The drawing connects station marks with straight lines. The GLB interpolates between them with
shape-preserving cubic curves. Its flat sides, open underside, simplified wheels and end caps are for
proportions only. The wheel centres are metadata, with the vertices in vehicle space. No rig, collision,
cabin or lighting is implied. The layout builder checks wheel and rim fit, steering envelope, arch heights,
section order and extents. Check wheel travel and steering in the actual game as well.

### Profile contract

The editor saves two objects. For an authored recipe place the first in `recipe.json` and the second in
`layout.json`. Add vehicle-specific provenance, credits, paint definitions and other recipe metadata before
authoring. Metres, X right, Y up, −Z forward. The origin lies on the road halfway between axles.

| Object | Fields |
| --- | --- |
| recipe | id, name, size [length, width without mirrors, height], wheelbase |
| layout | front_overhang, sill, belt, steer in radians, evidence, gear, sections |
| gear | track, section_mm, aspect in percent, rim_inches, rim_width in metres, axle_height under load, arch_radius |
| sections | Increasing [Z, height, top half-width] triples. Start at −wheelbase/2 − front_overhang and end one length later |

`tests/vehicle_build.py` exercises an invented tall van with different tyres, wheelbase, track and
sections. Its numbers are test data. They are not measurements of a commercial vehicle.

## 2. Build a driveable model

1. Share `datum.RunningGear` across wheel geometry, pivots, wheel housings and steering checks. Reserve
   room for the tyre at full lock and the liner, then place the seats, floor, eye, pedals and steering.
2. Solve cameras with marks distributed over the whole car. Check wheelbase and reprojection before
   fitting surfaces. Trace glass edges, shoulder, handles, lights, arches and bumper in multiple views.
   Keep an independent view for judging generalisation where possible. Report fit and holdout separately.
3. Fit continuous surfaces from those measurements. Derive mating edges once. Cut real openings for
   doors, glass and lights, add returns, then seals and small details. Inspect reflections across seams
   as well as the outline. Fit trim and lining against the same inner surfaces.
4. Build one detailed wheel and mirror its winding correctly. Check contact, normals, doors, seats,
   steering and visibility. Test lights through their covers, then again on the distance copies.
5. Label uncertain geometry. Do not copy the previous vehicle's glass curvature, bumper adjustments,
   material tuning, test thresholds or credits without new evidence.

The shared runner automates the sequence and verification. The scripts that define a specific body
and cabin are still authored per model. A profile does not contain enough information to recover them.

### Check the wheels first

For existing game assets the following is a quick read-only test. It needs the sheet and the full
body, without source photos, Blender, an installed game or a lighting cache.

```sh
python3 -m tools.vehicles.inspection assets/cars/model_y
python3 -m tools.vehicles.inspection assets/cars/vinfast_vf7 --profile "$work/layout/vinfast_vf7/profile.json"
```

The first form works with staggered tyres. The second also checks a profile with matching front and
rear running gear. The ID and nominal size must match. Compare each wheel's pivot and radius to
1 mm and tread envelope width to 5 mm. Both forms check left/right symmetry, axle order, radius,
ground contact and fore/aft tyre extents on referenced vertices. The 2 mm envelope tolerance allows
for sampling and packing. The rubber width midpoint can lie up to 6 mm from the pivot to allow for
the outside sidewall, with at most 1 mm difference between mirrored offsets. The test requires wheel-fl, wheel-fr, wheel-rl and wheel-rr with role wheel in
vehicle space and a rubber finish. It cannot prove that a matching sheet and mesh match the real car.
Check steering clearance in motion separately.

### Check mating surfaces before baking

Work from broad shape to local fit. Use the same measurements on the design mesh and
on the triangles the game loads. The [VF 7](../../recipes/cars/vinfast_vf7/README.md)
shows how to set the spacing, extent and limits for one car. Derive them again for the next.

1. **Constrain the surface between outlines.** Locate identifiable points on the panel in at
   least two solved views. Record uncertainty. Check their heights while moving the interior
   controls of the surface. Preserve shared edges and the tangent at the centre plane. A side
   silhouette alone leaves the crown of a bonnet unconstrained.
2. **Measure the joint.** Take closely spaced cross sections along an edge. In each section,
   locate the last point on the first panel. Sample across the seal onto the second panel.
   Reject holes, large peaks and valleys, including those between the endpoints. Check the
   corners separately where the seam turns into a pillar. Keep these overlapping tests out of
   the overall fit score. Report the change in each calibrated view, including regressions.
3. **Inspect moving highlights.** Sweep a light across the packed normals. Check the design
   mesh at the same pitch to locate damage from simplification. Preserve vertices only where
   needed, then repeat the reflection test and count triangles with seams included.
   Follow a rising crease with parallel tracks just off the edge. Sum any angular travel
   against the expected direction and check the local bend. Include the shallow panels
   below the crease. Check both sides after reduction, even for mirrored source geometry.
   Where two panels meet on a steep curve, use a section and sight line that see both.
   Inspect heights and reflected directions independently. Keep intentional shut lines
   outside the continuous part of the test. Check the transition at both ends in the game.
4. **Check what depends on the surface.** Derive the lining, glass grid and any moving contact
   points from the fitted shape. For a wiper, sample the blade along its length throughout
   its sweep in the game. Intersect the packed glass, count misses and bound the largest offset.
   Verify the test by deliberately using an earlier grid on a changed pane.
5. **Separate colour from light.** Keep pigment and camera exposure fixed while comparing
   gloss. Record estimated tint and clear coat separately from sampled colour. Drive visible
   transmission, cabin openings and baked daylight from the same glass definition. Change
   one pane in a fixture and verify that every dependent value follows it. Confirm that
   daylight rebakes when the transmission changes.

### Recipe interface

Use the [VF 7 plan](../../recipes/cars/vinfast_vf7/pipeline.json) as the working example. List
required measurement files in `measurements`, renames in `aliases`, the scripts and any helpers read
by each step in `surfaces`, `body` and `cabin`, and per-mesh triangle ceilings in `limits`. The runner
exposes ATUM, WORK, ASSET and MEASURED to scripts running in WORK. Keep authored modules beside the recipe.
Include a `kit.py` file with the recipe’s shared dimensions, paths and helpers. The driver tracks it
as an input to exterior packing even on a recipe without a cabin.

| Step | Contract |
| --- | --- |
| Surfaces, optional | skins.py writes skins.pkl from the survey |
| Body | body.py writes body.pkl and body.json, then the optional outline script checks the raw shape |
| Exterior | export.py writes body.glb.bin and sheet.json to ASSET. Accept `fast` to skip baking |
| Cabin, optional | lines_cab.py and cabexport.py use the raw shell, update sheet.json and write cabin.glb.bin. Declare the scan source and fabric names if used |
| Traffic | The shared reducer builds mid and far from the finished exterior and sheet. Set far_limit only with inspection |
| Verify | The outline script accepts the packed body path. The recipe test accepts the asset directory. The shared audit checks geometry, finishes, lamp coverage and budgets |

### Register a measurement plan

Give each measured recipe a `quality` filename in its pipeline. See the [example plan](../../recipes/cars/vinfast_vf7/quality.json).
Use stable view and trace names. Record an interior pixel to set the outward direction in each view.
Set sample counts, overall median and 90th-percentile limits and peak limits for vulnerable edges.
Lock those before evaluating a candidate. Keep camera solutions, units and sampling fixed when
comparing versions. Start a new baseline when they change.

The outline script selects relevant geometry in the vehicle frame, loads cameras and traces, and calls
`inspection.inspect(points, cameras, outlines, plan)`. Cameras expose place and sight as in
`photos.Camera`. The entries in `outlines[name]["tr"][view]` are ordered pixel pairs.
Pass only vertices used by faces. Use the same selection on the design and packed meshes.
The result carries signed millimetres at each sample, the peak index and XYZ of its supporting
vertex, statistics and failed limits. Read the plan at `ATUM_QUALITY`. When the driver supplies `ATUM_CONTOURS`, write that result
to the indicated JSON file. Reject local failures on a direct run too. An empty search strip fails.
A trace named in `excluded` still needs measurements and a reason. Include holdouts in a separate
report if available.

This test finds the furthest point in front of the camera within 30 mm along the contour from
each sample. A result can include a nearby feature such as a mirror or aerial. Keep the original
trace, identify the supporting vertex and check the two features separately. Reflections need their
own inspection. Use `visibility.reflected` over uninterrupted strips of paint, with the same pitch
and view each time. Check for both isolated kinks and broader reversals of reflected lines. Never
average across a seam or a deliberately sharp crease.

Use `shapes.displace(mesh, axis, offset)` for a measured sectional correction. The offset maps
an array of points to one distance per point. Apply it to every mating surface in the same order,
including trim and any cabin lines derived from the affected area. It transforms normals and checks
the local determinant at the vertices. Small gaps or intersections between samples still need inspection.

## 3. Spend compute only on approved geometry

First run the shape check from the Atum root.

```sh
python3 -m tools.vehicles.build "$recipe" "$work" fit
```

This stops after the raw shell and outline check. No cabin, lighting or reduction runs. Open
[inspect.html](inspect.html) locally and choose `WORK/fit/ID.json`. Select a trace and use the
slider or arrow keys to locate a miss. The peak position is in metres. Save a copy of a report
before rebuilding. Compare it with another report from the same survey using **Compare with…**.
After packing, switch between **Design mesh** and **Packed mesh**. All data stays in the browser.
The viewer checks the vehicle ID, trace names, sample counts and exclusions. The operator must
confirm that the same photographs and calibrations were used. This viewer requires a measured
report. Older scripts can still return a simple pass or fail to the driver.

Proceed when the shape and proportions are accepted.

```sh
python3 -m tools.vehicles.build "$recipe" "$work" preview
SAMPLES=32 python3 -m tools.vehicles.build "$recipe" "$work" release
```

Preview uses the actual panel, glass and cabin construction. Judge silhouette and part boundaries here.
Release traces exterior and interior shade and cabin daylight, packs the full meshes and generates traffic
copies. Use BLENDER to select the executable. The sample count above reproduces the benchmark setting.

Each mode writes into `WORK/MODE/ID/`. Preview and release also write `WORK/MODE/ID.json` with file
hashes, triangle counts, bytes and per-step timings. The default CLI leaves the game alone. After review,
repeat release with `--install assets/cars/ID` to copy only the verified files. Keep credits and the README
beside them. A preview can be copied to a separate destination. The driver refuses to put it beside release traffic meshes.

Keep WORK between runs. Content hashes check inputs, settings and outputs before reuse. The lighting
cache checks the actual geometry, plan, Blender executable, tracing script and output, including the
exterior that occludes the cabin sky. Changing only the quality plan reruns the outline and final checks. A paint-only edit may repack the car while reusing identical light
inputs. A different sample count requires new lighting. Damaged or interrupted stages rebuild. Add newly
read helpers and data to the plan and test invalidation when adding a stage. Use a fresh WORK after a
compiler, shared library, GPU driver or system change. The cache does not fingerprint the whole OS.

Run `python3 tests/vehicle_build.py`, the model-specific tests and the repository test groups.
Record timings on the same machine with the same worker load. Compare a fresh run, an unchanged rerun
and a representative edit. Include artist time separately.

## 4. Judge in the game

Save the original meshes and camera records. Compare the new release in the place with matching paint,
camera, traffic, weather and hour at both quality levels. Include an ordinary driving view, side and
three-quarter views, and close-ups of the changed surfaces. Check the seat, open doors, rolling wheels,
brakes and distance transitions in motion. Compare measured contours through their solved cameras.
A synthetic reflection sweep helps locate defects but cannot establish the real car's curvature.
Record remaining errors, excluded samples, bytes, triangles and target-device timings. Review one
benchmark before applying a change to a fleet. Pin the reviewed engine commit through the place's pin tool.
