# Building a vehicle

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

## 3. Spend compute only on approved geometry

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
beside them. Do not install an unlit preview into a release directory.

Keep WORK between runs. Content hashes check inputs, settings and outputs before reuse. The lighting
cache checks the actual geometry, plan, Blender executable, tracing script and output, including the
exterior that occludes the cabin sky. A paint-only edit may repack the car while reusing identical light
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
