# Exterior Model Y wipers

> Describes the car used until 23 December 2026. The one that replaced it is in [godot-car.md](godot-car.md). The scripts named below are in Git history.

20 December 2026 · Local implementation on c5abae3, tested against the 15ac1fa generated project. Metal inspection and package verification remain with the coordinator.

## How the exterior follows the driver

[Main](../godot/malibu/main.gd) applies the current simulation angle to the visible car after scenery animation. The [existing cycle](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/wipers.gd) still owns speed, dwell and park. Switching cameras mid-stroke updates the newly visible rig on its first frame. During arm withdrawal the cabin stays active. No extra clock, input, save field or change to the cockpit.

[The helper](../godot/malibu/exterior_wipers.gd) finds the 24 existing seven-sided cylinders among the roof parts in the v1 vehicle. Each has 46 vertices. A 1 mm centre tolerance accounts for the asymmetry of the seven-sided bounds. Binding consumes each match once in any rig order. If a match is missing, the whole pair remains parked with a warning. No new mesh, material, asset, dependency or bake. Added runtime source totals 3,092 bytes before packaging.

The original [bladePair](../src/coachMechanisms.js#L7) uses the same pivots as the [driver](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gd) with a different arm, connector and ten rubber segments per side. The only hand port is this layout and the swept section of [roofAt](../src/modelY.js#L239) in vehicle metres. Godot's cubic_interpolate_in_time uses the square root of chord length for Three's centripetal spacing. Only the first two of eight intervals are reachable. The pose times the inverse parked pose preserves cylinder radii. Park restores exact identity. Recheck control points and binding if the canopy, pivots or bake change.

## Verification

[Headless results](../records/runs/engines/exterior-wipers/headless.log) cover 290 ticks per stop at 60 Hz. [Node](../godot/tests/exterior_wipers.mjs) reads the local canopy and roofAt function from modelY.js and runs the original bladePair and advanceBlades without WebGL. [Godot](../godot/tests/exterior_wipers.gd) reverses rig order and compares every imported vertex with its source transform. The maximum gap over 640,320 comparisons was 0.00819 mm rounded up. This covers dry Auto, wet Off, a full I stroke and dwell, III overriding dwell, IV mid-sweep, wrap and Off returning to park. Wet assisted trips reached the pier and shop with 71 and 74 Auto cycles. These are simulation steps without frame timing.

[Full scene checks](../godot/tests/exterior_wiper_views.gd) exercise hidden and visible rigs, pause, sill withdrawal, exit, charging lock, reentry and all fourteen camera poses. The charging test places the pedestrian at the pump and back at the door. Camera checks cover matching transforms and all segment centres in the frustum. They cannot establish occlusion, glass sorting, perceived contrast or frame cost.

Use Node 24 with the repository dependencies, GODOT set to the 4.7.2 executable and BASE pointing to a generated MalibuOne project. Stage on the same APFS volume. Leave the original cache and player directory untouched.

```sh
WORK=$(mktemp -d /tmp/ExteriorWipers.XXXXXX)
P="$WORK/MalibuOne"
cp -cR "$BASE" "$P"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$WORK")\"|" "$P/project.godot"
cp godot/malibu/{main,exterior_wipers}.gd "$P/"
node lab/cabin.mjs
node godot/tests/exterior_wipers.mjs "$P/data/exterior_wipers.json"
"$GODOT" --headless --path "$P" --script "$PWD/godot/tests/exterior_wipers.gd" -- --capture-trial
"$GODOT" --headless --path "$P" --script "$PWD/godot/tests/exterior_wiper_views.gd" -- --capture-trial --verify
```

The small native runner needs exterior_wipers.gd alongside windshield.gd, the Node vector generation step above and the exterior_wipers test with --capture-trial. Keep the vectors in temporary test data. The views script requires a full generated project.

## Coordinator's Metal comparison

Use the assembled scripts and shaders in a disposable project with its own custom user directory. The script writes fourteen PNGs and exterior_wipers.json with camera, angle, mode, step, calls and primitives.

```sh
OUT="$WORK/views"
mkdir "$OUT"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/exterior_wiper_views.gd" --quit-after 160 -- --capture-trial "$OUT"
```

Compare off and peak at tick 45 from each side. Look for a stationary duplicate, clipping or missing rubber. Check out, return and park, then compare continuous at tick 32 with switch eight ticks into IV. Confirm the same fixed camera within each stop. Capture cost is separate from real-time driving.

## Combined Metal verification

The [14 rendered poses](../records/runs/engines/visual-parity/rain-glass/exterior_wipers.json) used the matching c38abf1 project and Dummy audio. The camera stayed fixed per stop. Each off and parked pair matched exactly in raw RGB. Peak differed from Off by at least four luma levels at 5,627 pixels at the shop and 6,559 at the pier. See [shop outward](../records/runs/engines/visual-parity/rain-glass/exterior-shop-out.webp), [shop peak](../records/runs/engines/visual-parity/rain-glass/exterior-shop-peak.webp) and [pier return](../records/runs/engines/visual-parity/rain-glass/exterior-pier-return.webp). No duplicate parked blade was apparent. The dark arms have low contrast over the dark dash.

Set MALIBU_EXTERIOR_REEL=1 when running [wiper_reel.gd](../godot/tests/wiper_reel.gd) with --capture-trial and an empty output folder. The 300-frame silent demonstration advances twice per frame at 60 ticks per second and uses an inspection camera outside the vehicle for frames 90–191. The rendered angle matched the simulation on each camera change and the blades finished parked. The standard camera transition test also covered withdrawal, charging and reentry.
