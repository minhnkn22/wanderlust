# Measured exteriors for traffic cars

The Grand i10, Morning, CX‑5, Vios, Limo Green, Minio Green, EC Van and VF e34 use the same
surface and reflection checks. The four VinFast taxi or delivery versions inherit their base
body. Their own colours, trim and signs stay in the variant recipe.

Start with the [vehicle production protocol](PIPELINE.md). Each model keeps its sources,
camera calibration, dimensions, construction lines and design choices in its recipe folder.
[common_cars.py](common_cars.py) operates on those surfaces, before the panels are cut, and
provides settings for [pack.py](pack.py). No photographs are needed to build the meshes.

## Fitting another vehicle

1. Fit the hull and large panels against the survey. On a pressed line whose height tapers
   along a door, `ridge` filters the path and rise by distance. The defaults are 52 mm
   along the trace and 3 mm of extra rounding in quadrature across it. Each flank of
   the fold can take a constant width or a sample at every station. A line that dies
   away meets the unpressed panel at zero slope. Use the same field in the hull fit and
   when cutting panels. Keep the main wheel arches and sharp styling lines independent.
2. Inspect both sides of every opening. Where two fitted sheets separate at a shared
   measured edge, `seat` fits a local Gaussian displacement to the same 3D guide on each
   one. Set the range in sheet coordinates. Use a smooth envelope to protect adjacent
   landmarks, then cut the shut line with the normal gap and returns.
3. Fit half a windscreen over a uniformly sampled plane. Call `screen` with the measured
   foot, header and pillar. The initial fit sets the perimeter. A sparse solve controls
   the bow between those supports and the variation in curvature along and across the
   glass. It includes a square tangent at the mirror plane. The solve rejects more than
   1 mm of movement at the projected frame samples. Choose the longitudinal curvature
   from sections on that model. Its value in inverse metres is the magnitude of the
   second derivative over the recipe plane. It is a styling estimate when the survey
   only constrained the edges. On three cars the reflected border formed a point in
   plan. `aperture` rounds the inner ceramic edge across the centre, leaving the outer
   opening and pillars in place. Lay down the wipers after these changes.
4. Pass `highlights` the wheel hubs, the Z limits of the bonnet crown and rectangles
   covering the broad door panels. Each pull adds a centre in Z and Y and a length.
   Preserve the door surface below that handle and 65 mm beyond its ends, within
   90 mm vertically. This keeps a local shadow from spreading across one long
   triangle. These are model-specific coordinates in metres.
   It preserves the matched vertices and normals on both sides through simplification,
   including an intact turned ring of rubber per wheel. Use the same settings for the
   quick preview and the shaded body.
5. Inspect the lit GLB and both distance meshes. A preview can hide problems introduced
   when lighting weights influence simplification. Keep the traffic limits at 12,000
   and 2,500 triangles. Check the wheel contact through a full turn and review the
   vehicle in the game under changing light.

The Morning and Grand i10 use a closed pull swept above the recess in the door.
A raised strip had left a burr at one end and parts of its return passing back
through the paint. In `pull`, sample the two edges of the measured outline on
the cutter's flat map. Use 33 sections, rounded at the tips, each with twenty
points around it. The end of each leg follows the depth of the cup, with a
nominal 4 mm overlap. The bridge starts 52 mm in from each tip with its inner
face 4 mm above the unpressed panel. Those depths are estimates. The tests
look through all four pulls on both cars, check each foot enters the door and
require at least 2 mm of clear space across the bridge. With a contrasting
material, set `pull_finish` so the handle retains its shape too.

For solid sweeps, use `shapes.tube(..., outward=True)`. The sign of the section
area determines which way the side faces and normals point. Use one winding
along the path. The start and end caps each have their own direction. Keep
the original order of the points when a lip or hinge relies on those indices.
Check a view with backfaces culled. In a two-sided depth view an inside-out
handle can still look solid. The packed tests also measure the signed volume
of all four closed grips on the Morning and Grand i10.

## Checks

Run in an Atum checkout with the dependencies in the [tool guide](README.md).

```sh
python3 tests/common_cars_tools.py
python3 tests/common_cars.py
```

The second command also accepts a directory of cars or a single vehicle directory.
It assembles taxi variants before testing. The measured regions are fixed in vehicle
coordinates, independently of the reduction settings.

* The windscreen check samples 69 longitudinal sections across the middle 680 mm.
  At 10 mm intervals in plan it measures how far the reflected direction turns in
  the vertical section. It checks the smallest step and the largest range of steps
  on any one track. It also measures the glass height above the chord at mid-span.
* The bonnet and door checks compare each reflected ray with the direction halfway
  between its neighbours. The pitches are 4 mm along the bonnet, 10 mm across it
  and 3 mm along the sides. They include comparisons of corresponding rays on
  both sides of the car. The rear panel on the van and both panels on the e34 are
  part of the fixed body.

### Side windows

For a pane cut from a side panel, use
`common_cars_glass.side_panes(meshes, highlights["held"])` before packing.
The seal and all three rolled strips keep their positions. The clear area gets
its own smooth surface, so a crease or a rapid change in the slope of the
adjacent metal need not run across the glass. Check the fit with the full
window and rubber in place.

[The fitter](common_cars_glass.py) accepts a single rolled outline per piece
with a lateral position X for each height Y and longitudinal station Z.
A quintic radial basis function with a quadratic tail fits the measured
samples. Reject a mismatch over 0.1 mm at the frame or 3.2 mm in the pane.
Sample the new surface at 10 mm vertically and 23 mm along the car.
Where the glass turns in more sharply, the i10 uses 7 and 18 mm. Derive both
directions of slope from the same fit, including at the edge. Retain the
resulting face samples through the close reduction. The fitter checks every
selected pane before replacing any of them.

The checks compare each reflected direction with the halfway direction of
its neighbours, 5 mm away vertically or longitudinally. They exclude the
roll and a 17.5 mm margin, compare the covered areas on both hands and retain
the worst 95th percentile and peak across both axes and all sampled panes.
These controlled pairs used the same lighting and the same packed surfaces
outside the tint finish. Angles are in degrees.

| Vehicle | Before p95 | After p95 | Before peak | After peak |
| --- | ---: | ---: | ---: | ---: |
| Grand i10 | 0.495 | 0.158 | 1.258 | 0.365 |
| Morning | 0.270 | 0.125 | 1.045 | 0.278 |
| CX‑5 | 0.246 | 0.122 | 1.038 | 0.188 |
| Vios | 0.171 | 0.079 | 0.591 | 0.191 |
| Limo Green | 0.307 | 0.116 | 1.149 | 0.253 |
| Minio Green | 0.350 | 0.090 | 0.880 | 0.275 |
| EC Van | 0.184 | 0.050 | 1.177 | 0.362 |
| VF e34 | 0.123 | 0.050 | 0.521 | 0.137 |

## Allowance for wheels and plates

Keep three different references for a wheel if its construction needs them.
The centre of a badge in a photograph, the turned lip and the steering pivot can
all differ across the axle. On the e34 the pivot is 85 mm inboard of the badge.
The same pivot now drives the well fit, wheel masks and exported steering rig.

1. Pass both front tyres and the hubs in metres to `front_well`. The calculation
   uses the rubber after orientation, with complete spin and Ackermann steering
   through ±0.60 radians of traffic input. The inner shoulder can be nearest the
   wall at an intermediate steering angle.
2. `wheels.planted_inboard` allows for the motion of a planted tyre relative to
   the suspended shell. For a conservative wall it uses the full unrestrained
   pitch and roll bounds of 0.074 and 0.095 radians and up to 2.8 mm of heave,
   including the extra pitch from road texture. Taking the pivot height in full
   covers a body axis anywhere between road and axle. The 25 mm bump travel
   setting in `chassis.gd` further limits the motion in the game.
3. Place the inner liner at least 6 mm behind that bound. Cut the floor to the
   back of the 4 mm liner. Along the car allow the whole wheel's bounding sphere
   plus movement from pitch. Undo any later length or width correction before
   cutting that recipe's panels.
4. Check the outer arch, closure panels and bumper returns separately. The inner
   bound alone cannot see them. On a small tightly fitted car, `outside.arch`
   can reduce the radial lip inset and the hidden taper without moving the
   measured edge. See the Morning and Grand i10. Where the contour of the
   opening itself cuts through the wheel, adjust the guide on the measured
   surface and reuse it for the cut, folded edge, inside liner and nearby trim.
   Do that work before fitting a taxi livery. On the shaded release, check
   for a long chord across the liner that flattens the crown just where
   the tyre passes. If so, use `liner_crown` to preserve a narrow band on
   both sides of the axle. Measure again after reduction.
5. Check the finished car with wheels planted on level ground, in a turn and
   over the working travel of the suspension. For this release the extra
   inspection used 17 steering settings, recorded turns and simultaneous
   steering, pitch, roll and heave with a 30 mm travel setting. It compared
   stationary triangles with the envelope swept out by spinning rubber. These
   checks are for undamaged cars.

For a deep registration recess, call `plate_mounts` with the exact plate poses
from the sheet before packing. The backing fits under both long and short formats.
Its depth comes from the bumper or tailgate sampled in the plate frame. The
290 × 76 mm carrier, rounded corners and interface allowances are estimates.
The game still applies its own replaceable number and pressed 3 mm plate.
Use `plate_fit(rows, sheet, replacement=(.33, .165), front=(.52, .11))`
on the assembled packed vehicle. It checks the declared size of each
plate and the replacement sizes selected by the game. Pass your own
widths and heights in metres, or `None` for an unavailable format.
The short replacement applies to both ends, the long one to seats
accepting a long front plate. The test includes vertices, intersections
of triangle edges with the rectangle and its corners. A narrow upright
rib can pierce the number between sampled points. The median support
gap uses the central 240 × 60 mm at most. The image sits 2 mm out
from the centre. A body reaching 1.8 mm or a central gap reaching 8 mm
fails. Missing support gives an infinite gap.

## Contact in traffic

The moving wheel on the close car has to roll. The two copies in
`distant.gd` stand as a single mesh. A tyre that rolls smoothly can still
float above the road in a distance copy when the reducer merges the lowest
points of the tread.

1. Measure the signed difference in millimetres with
   `traffic_contact.gaps(whole, rows, sheet)`. Positive values mean that the
   reduced tread sits higher than the close car. Use the assembled car as
   the reference for each wheel, including its own suspension height and
   any deliberate tyre compression. Check both distances.
2. Use `far.py --match-contact` when the copies need help. After reducing
   and assigning materials, `traffic_contact.match` leaves a tyre within
   1.5 mm of the reference alone. Otherwise it follows the connected facets
   at the foot of that tyre, across the joins in the material. The shift
   falls to zero with a smooth tangent at 45% of the height to the hub.
3. A low point well ahead of the hub can turn into a bulge when lowered.
   Try drawing the foot towards the axle by 9%, 18% and 25%. Keep a change
   only if the lower outline comes closer to the original by an average of
   0.15 mm or more and the worst difference stays within the previous peak.
   Compare the supporting lines in 25 directions through the lowest 120
   degrees of the tyre. Transform the normals with the inverse transpose.
4. Use `python3 tests/traffic_contact.py` for synthetic checks. Add one
   or more folders to check their assembled mid and far copies as well.
   Recheck [outlines](outlines.py) from eight directions, including the
   projections at 18 and 40 metres.

If a far copy loses too much of the lower arc, try `--far-tread` before
raising the weight of the entire tyre. The option uses each wheel's loaded
height. It raises the error cost fivefold with a floor of 0.65 on the
lowest 15% of the distance from the road to the axle. The extra cost fades
to zero by 42%. Check the final gap and the outline again after
`--match-contact`. Keep the setting in the model recipe.

Two trials used the same wrapped surface within each model. The reference
multiplied the whole tyre cost by 2 on the Morning and 1.5 on the VF e34.
Both trials allowed 2,500 triangles and used the same contact correction.
The percentages below sum the excess and missing silhouette areas at 40 m
across eight views. CPU seconds cover the far reduction only and will vary
by build host.

| Vehicle | Setting | Mean area error | Worst area error | Peak gap, mm | CPU s |
| --- | --- | ---: | ---: | ---: | ---: |
| Morning | Whole tyre | 1.953% | 2.356% | 0.22 | 92.0 |
| Morning | Tread | 1.902% | 2.353% | <0.01 | 73.3 |
| VF e34 | Whole tyre | 2.696% | 4.931% | 0.39 | 118.5 |
| VF e34 | Tread | 2.476% | 4.371% | 1.23 | 77.4 |

Check both lamps again after the reduction. The VF e34 lost the left
headlamp on the 2,500-triangle copy after the indicators were fitted.
`--priority-lamp beam` doubles the simplification weight on just that
finish in the far copy. A separate aperture test checks the result
head-on. A higher weight cannot recover a light already lost in the wrap.
On the e34 and CX-5 the loss ceiling was raised from 0.00065 to 0.0012
to let thinning reach the same triangle budget.

A thin part can disappear altogether in the wrap. Supply `far.main` with
`details` in that case. Each static component is a tuple of finish, positions,
normals, triangles and per-vertex openness. It shares the traffic body node
for that finish. Reserve the triangles before reduction and check that the
detail meets the simplified surface at both distances. For the Grand i10
the retained component is the [roof aerial](../../recipes/cars/hyundai_grand_i10/traffic.py).

### Finish assignment and verified wraps

The cast surface takes its finish by a majority of its three nearest
visible samples. Distance limits can leave only one or two samples in
reach. Count only the valid votes and break ties with the closest. For
example, two absent neighbours could both refer to the first
sample in the mesh and put headlamp light on a wheel. The packed audit
checks which light finishes each wheel actually had on the close car,
as well as checking that the body still has its lights.

For repeated trials of distance settings, pass `--kept` and the path to
a private work directory to [far.py](far.py). The wrapped surface is
large and is stored as a local Python pickle. Use only your own trusted
work files, with one writer per folder. The accompanying `.skin.json`
records the digests of the input and output files. Its key includes the
assembled base and variant sources, the actual arrays and finishes after
separating windows, the wrapping code, the sample share and spacing, and
the NumPy and SciPy versions. A changed source or an incomplete cache
entry causes a fresh wrap. Edits confined to the final reduction can
reuse the same surface. The normal release path needs no persistent wrap.

## Rebuild and inspect

The [batch runner](PIPELINE.md) selects the base of a variant, records the inputs and
builds privately. For all twelve, run these commands from the repository root. Use a
private directory on a local disk and keep the same path for verified cache hits.

```sh
work=$(mktemp -d)
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -m tools.vehicles.fleet --build "$work" --jobs 1 --report "$work/checks.json" \
    hyundai_grand_i10 kia_morning mazda_cx5 toyota_vios \
    vinfast_limo_taxi vinfast_minio_taxi vinfast_ecvan_taxi vinfast_vfe34
python3 tests/common_cars_tools.py
python3 tests/common_cars.py "$work/assets/cars"
python3 -m tools.vehicles.arches --dense --report "$work/arches.json" "$work"/assets/cars/*
```

Run a single recipe with `ATUM_OCCLUSION=cpu SAMPLES=128` to match the batch.
The sampler builds a local library with `cc`. See [the tool guide](README.md) for
dependencies. Use a fresh work directory after editing the fit. Taxi scripts accept
a saved body shape and need a matching base in a sibling folder. The e34 recipe emits
both car folders together. The other three variants compile their own shade and
save just the differences at close range. Each has its own complete traffic meshes.

### Rebuild traffic only

Use the close meshes from the same revision as the recipes. Copy the car
folders together to keep variants beside their bases. The Grand i10 aerial
uses the two end points saved by its trim script. Recreate that small
intermediate if necessary. No new occlusion trace is needed.

```sh
set -e
work=$(mktemp -d)
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
export PYTHONPATH="$PWD/tools${PYTHONPATH:+:$PYTHONPATH}"
cars="$work/cars"
mkdir "$cars"
for id in hyundai_grand_i10 kia_morning mazda_cx5 toyota_vios \
    vinfast_limo vinfast_minio vinfast_ecvan vinfast_vfe34 \
    vinfast_limo_taxi vinfast_minio_taxi vinfast_ecvan_taxi vinfast_vfe34_taxi
do
    cp -R "assets/cars/$id" "$cars/"
done
export WORK="$work" ASSET="$cars/hyundai_grand_i10"
for part in shape trim traffic
do
    python3 "recipes/cars/hyundai_grand_i10/$part.py"
done
python3 -m tools.vehicles.far --match-contact --far-limit .0012 --far-tread --priority-lamp beam \
    "$cars/vinfast_vfe34" "$cars/vinfast_vfe34_taxi"
python3 -m tools.vehicles.far --match-contact --far-limit .00065 --far-tread --paired-stops "$cars/kia_morning"
python3 -m tools.vehicles.far --match-contact --far-limit .0012 "$cars/mazda_cx5"
python3 -m tools.vehicles.far --match-contact "$cars/toyota_vios" \
    "$cars"/vinfast_limo* "$cars"/vinfast_minio* "$cars"/vinfast_ecvan*
python3 tests/common_cars.py "$cars"
```

Only copy back `mid.glb.bin` and `far.glb.bin` after the checks pass.
If the close car has changed, rebuild the base and its variants first.

## Estimates and limits

The transverse bow of the glass and the outward curvature up each windscreen come
from modelling. The solved cameras and traces constrain the frame. The table gives
the longitudinal prior and the largest movements relative to the previous fitted
sheets. Frame samples are projected onto that fit along the foot, header and pillar
on the measured half, clearing the mirror plane by 1 mm. Middle samples are grid
vertices between the foot and header within 400 mm of the centreline.

| Body | Prior (1/m) | Frame (mm) | Middle (mm) |
| --- | ---: | ---: | ---: |
| Grand i10 | 0.078 | 0.10 | 19.20 |
| Morning | 0.110 | 0.31 | 30.35 |
| CX-5 | 0.120 | 0.08 | 3.68 |
| Vios | 0.075 | 0.13 | 15.58 |
| Limo Green | 0.115 | 0.52 | 11.68 |
| Minio Green | 0.110 | 0.11 | 4.20 |
| EC Van | 0.240 | 0.17 | 6.81 |
| VF e34 | 0.255 | 0.49 | 5.07 |

These differences measure how much a fit changed. The photographs cannot establish the
same precision on the real cars. The largest change is on the Morning, whose previous
pane dipped inwards. The clear opening inside the ceramic edge moves up to 5.09 mm
on the Grand i10, 4.12 mm on the Morning and 8.42 mm on the Limo. The front wipers
follow the new glass. Their spans come from the previous recipes. The taper, arm,
spindle and saddle dimensions and parked heights above the lower edge are estimates.
These exteriors have static blades. Use the cabin's rain rig on a playable interior.

The tests also cover four model-specific problems.

* The Limo’s tailgate ends just above a dark bumper at about 660 mm above the
  road. Retain the local paint vertices around the measured join. The longest
  triangle edge across the test strip must stay below 22 mm. This limits how
  far a point in shadow can darken the paint beside it.

* The Vios bonnet runs beside an upper lamp lens and a wing. At 37 stations per
  side, view this join from 45 degrees. Measure points 6.5 and 13 mm from the
  surveyed line on both sides and extrapolate to that line. The result estimates
  the step across the gap and omits the rolled returns.
* On the CX-5, look down 22 degrees from in front at the outer ends of the wiper
  tray. The check fails if any sampled ray reaches 40 mm behind the fitted foot
  without meeting a surface. It covers a 47 mm strip at 0.5 mm pitch on each
  of 120 sight lines.
* For the Minio, compare the end outlines in the four saved camera views, and
  verify that the corrected area stays at least 30 mm beyond every swept wheel
  sphere. The [recipe](../../recipes/cars/vinfast_minio/README.md) explains the
  tradeoff among the photographs and published sizes.

The reflection tests sample named regions of the released surfaces. Creases, moving
attachments and contacts outside those regions still need a visual check. Game
frame rates, livery colours and tint under the destination scene lighting need a matched road run.

## Choosing a lighting budget

Two controlled trials used the preliminary Morning and e34 exteriors, before
the final changes to the sweep winding. Each sampler saw exactly the same raw
positions, normals, triangles, clear materials, ground plane and separated
wheels. The reference was a single-threaded Blender trace at 32 samples.
The CPU sampler uses a 40 µm ray offset. Times are CPU seconds for tracing,
including local compilation. They do not include reduction or distance meshes.

The columns for ambient occlusion measure absolute differences in openness
on a 0–1 scale. RGB differences are on a 0–255 scale, averaged across the
foreground in four neutral inspection views at 540 × 270 pixels. The views
cover the whole car, the flank and both registration recesses. This compares
the same raw geometry, with backfaces culled, before the final reduction.

| Body | CPU samples | Seconds | Mean AO difference | 95th percentile | Mean RGB difference | RGB 99th percentile |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Morning | 32 | 35.5 | 0.0185 | 0.0573 | 0.642 | 4 |
| Morning | 64 | 55.6 | 0.0138 | 0.0417 | 0.459 | 3 |
| Morning | 128 | 173.5 | 0.0116 | 0.0339 | 0.362 | 2 |
| VF e34 | 32 | 25.3 | 0.02 | 0.0625 | 0.735 | 4 |
| VF e34 | 64 | 51.9 | 0.0153 | 0.0469 | 0.526 | 3 |
| VF e34 | 128 | 163.8 | 0.0131 | 0.0417 | 0.418 | 3 |

Low average differences can hide grain. On the same door regions as the
reflection tests, sample openness at 2 mm intervals in both directions.
Compare each sample with the average of its neighbours 6 mm away. The
numbers below are the 95th percentile of that absolute departure scaled
to 255. They include any small real variation in shadow. The 96-sample
test shaded just the matching door finishes against the complete scene.

| Body | Measurements | Blender 32 | CPU 32 | CPU 64 | CPU 96 | CPU 128 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Morning | 155,160 | 0.555 | 1.320 | 0.882 | 0.645 | 0.484 |
| VF e34 | 159,780 | 0.701 | 1.378 | 0.948 | 0.674 | 0.518 |

At 128 samples, both cars had less variation than the reference at the 95th
and 99th percentiles. This was the first common setting to meet that goal in
these trials. The extra rays matter most on the painted doors where grain
appears in otherwise smooth reflections.
