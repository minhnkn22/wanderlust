# Native driver windshield

19 December 2026 · Local implementation based on 64f231e. Metal acceptance and packaging remain with the coordinator.

## Driving

Use preset 1, then **V** for rain. **/** cycles Auto → Off → I → II → III → IV → Auto and displays the browser's mode notice. Auto starts above 0.07 rain and accelerates with absolute vehicle speed. Off and dry Auto finish the current stroke. I and II dwell at park for 3.6 and 1.4 seconds respectively. III and IV run continuously. Manual selections also work in dry weather.

Escape freezes the simulation, including the drops. V and slash ignore paused input. Slash ignores Shift, walking and transfers. Exiting parks the blades and preserves the selection for reentry. Presets reset to Auto. Native v1 manual and auto saves add only the optional integer `wipers`. A missing, malformed or out-of-range value selects Auto. Loading starts from park with fresh transient water and motion state. No browser or player profile migration.

## Reuse and limits

- [Browser timing](../src/cabinSystems.js#L90), [controls](../src/play.js#L4027) and [driver update](../src/play.js#L5889) define the contract. [Native game](../godot/malibu/game.gd) advances [the cycle](../godot/malibu/wipers.gd) on its existing simulation step. [Main](../godot/malibu/main.gd) synchronizes only the driver camera. [Pacific](../godot/malibu/pacific.gd) still owns exterior rain, lighting and audio. [Scenery](../godot/malibu/scenery.gd) still owns the door and side window.
- [The baker](../godot/bake.js#L111) flattened [the original washers](../src/rain.js#L4) into 46 parked cylinders. The supplied Window-4b9f53b cockpit is byte-identical to next-681828e's cached cockpit. [The native pane](../godot/malibu/windshield.gd) finds 52-vertex parts by parked centre within 0.1 mm, then applies the new pose times the inverse parked pose. At park it restores identity. A changed bake must pass the binding test. No new model, texture, dependency, subscription or export. [The separate exterior recipe](../src/coachMechanisms.js#L7) uses a different canopy and stays parked in this trial.
- The omitted shader pane uses the existing [upholstery grid](../src/upholstery.js#L46) in car-local metres, +X right, +Y up, −Z forward. One native PlaneMesh grid bent into an ArrayMesh adds 615 vertices and 1,120 triangles only drawn in wet cockpit views. It inherits cockpit layer 2, excluded from mirrors. Driver glass and blade points share one surface function. [Water](../godot/malibu/windshield.gdshader) takes the younger of the last two blade passages at each point, preserving previous return age during intermittent stops. It adapts the original bead, drift and runnel functions with alpha shading and highlights to avoid a screen copy. Browser scene refraction and water on other panes remain outside this slice. Three new runtime source files total 8,511 bytes before packaging.

## Local verification

Run from the repository root with Node 24 and installed lockfile dependencies. The [runner](../godot/check.mjs) stages temporary data, generates [reference frames](../godot/tests/wipers.mjs) from the production Three.js functions without WebGL, and runs [the native checks](../godot/tests/wipers.gd) under a separate test profile. Each Godot invocation has a 90-second limit.

```sh
export GODOT=/tmp/wander-godot472/Godot.app/Contents/MacOS/Godot
BASE=/Volumes/AtumRelease57/Wanderlust-Malibu/Window-4b9f53b/MalibuOne
node lab/cabin.mjs
node godot/check.mjs "$BASE"
```

| Check | Evidence |
| --- | --- |
| Node 24.18.0 | Cabin optics, reverse selection and blade park passed. |
| Godot 4.7.2 headless | 1,390 steps at 60 Hz matched the browser with zero reported maximum error in phase, angle, rate, wait, previous rate and parked age. Includes threshold rain, reverse, speed saturation, intermittent restart, dry manual and switching off mid-cycle. |
| Geometry and controls | Five poses × 46 parts, maximum sampled centre or endpoint error 0.000000537 m rounded up. Pause, V, slash, J, K, Shift+L, assist, exit, reentry, independent slots and simulated legacy/malformed fields passed. Focused rerun also verified exact dry return to identity after the final pane adjustment. |
| Existing native suite | 954 handling and 4,000 traffic comparisons, 80 arrivals, gameplay, cross-process resume, people, counter, boarding and window passed. |
| Omitted | Headless verifies mesh and shader inputs only. No rendered pixels, shader compilation on Metal, frame timings, browser jobs, full npm suite, release build, packaging, CI or deployment. |

## Coordinator's matched Metal check

Use a new disposable folder on the build volume. Keep the generated ground and apron shaders. Copy the current game scripts and both cabin shaders. The [capture script](../godot/tests/wiper_views.gd) additionally requires the save-isolating capture flag. It passed a headless script parse only.

```sh
WORK=$(mktemp -d /Volumes/AtumRelease57/Wanderlust-Malibu/Wipers.XXXXXX)
P="$WORK/project"
OUT="$WORK/views"
mkdir "$P" "$OUT"
cp -R "$BASE/." "$P/"
cp godot/malibu/*.gd godot/malibu/window.gdshader godot/malibu/windshield.gdshader "$P/"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$WORK")\"|" "$P/project.godot"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/wiper_views.gd" --quit-after 120 -- --capture-trial "$OUT"
```

Inspect all eight PNGs and `wipers.json` for matched camera, angle, dwell, calls and primitives. Compare `off` against `out` at step 31 and `off-park` against `park` at step 91. Water should remain beyond the two arcs, disappear behind each moving rubber strip, and refill by step 180. Check for an unobscured dry road, no stationary duplicate blade, and no droplets on the dashboard. A fixed capture cannot establish real-time frame cost.

The windshield follows cabin visibility through arm withdrawal. The Metal window_exit test switches rain on at F and compares the displayed angle with the simulation every frame. Both drivers passed for 35 frames from the sill and 70 from a lean.
