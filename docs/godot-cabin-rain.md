# Rain on the cabin windows

> Describes the car used until 23 December 2026. The one that replaced it is in [godot-car.md](godot-car.md). The scripts named below are in Git history.

20 December 2026 · Isolated Godot 4.7.2 Metal comparison from 018c812 on the c38abf1 generated MalibuOne data.

[Windshield](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gd) now draws six additional wet surfaces. All use the existing [wet shader](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gdshader), opaque colour and depth snapshot, 8 cm depth guard and simulation clock. The cabin layer keeps these out of the mirror cameras. The wet parent hides the whole set in dry weather and the cabin hides them in exterior views. No new viewport, dry screen reader, texture, dependency or saved state. The six runtime source files total 35,437 bytes, up 4,229.

* The driver layer borrows the [curved door mesh](../godot/malibu/scenery.gd) and the [moving edge](../godot/malibu/window_edge.gdshaderinc) from the tint. Glass coordinates move with the 0.722 m native drop and stop at the edge. A fully lowered window hides the layer. The depth guard includes the tint's pillar bias. Drawing the water after the tint avoids an unstable tie at their shared centre.
* The bake skips shader-only glass. Five quads reconstruct the midplanes of [trim.js](../src/trim.js#L97), including the 0.132 rad side tilt and 0.763 rad hatch. The passenger rectangle ends at the [A-pillar](../src/interior.js#L130) to prevent double rain over the windshield. These are hand-transcribed dimensions. Recheck the geometry after changing the source car. The existing gap between the curved driver window and B-pillar remains unfilled.
* [Browser rain](../src/rain.js#L141) supplies the glass coordinates and drift. Side glass uses Z/Y, roof X/Z and hatch X/up-slope in metres. Unswept panes ignore wipe age and residue. The assembled front and roof use accumulated travel for the moving 26-cell layer and runnel offset. Instantaneous drift controls tail shape and direction. Side and hatch drift stay constant at −0.91 and −0.60. The front test variants copy the same travel phase.
* This covers wet optics only. [Cabin reflections](../src/cabinGlass.js) and dry tint on the omitted surfaces remain separate. Transparent scenery is absent from the opaque snapshot. The depth guard can suppress wet effects near the glass and sampled views cannot prove isolation for every pose. Looking back into the car from outside still shows the existing clipped driver mesh.

## Frozen Metal views

The [capture](../godot/tests/cabin_rain.gd) disables one wet pane at a time, then compares zero displacement and normal optics in the same frozen scene. The [pixel test](../godot/tests/cabin_rain.py) counts raw PNG pixels changing by at least four in any RGB channel. The WebPs are viewing copies. The [measurements](../records/runs/engines/cabin-rain/cabin-pixels.json) below show changed pixels and the subset test for displacement as separate comparisons.

| Pane | Moonbucks 11:00 | Pier 11:00 | Pier 21:00 | Matched pair |
| --- | ---: | ---: | ---: | --- |
| Driver | 43,554 / 7,866 | 46,751 / 13,293 | 40,953 / 9,158 | Shop [off](../records/runs/engines/cabin-rain/shop-Driver-base.webp) · [on](../records/runs/engines/cabin-rain/shop-Driver-on.webp) |
| Passenger | 17,288 / 8,829 | 15,646 / 3,705 | 11,937 / 1,942 | Night [off](../records/runs/engines/cabin-rain/night-Passenger-base.webp) · [on](../records/runs/engines/cabin-rain/night-Passenger-on.webp) |
| Rear left | 9,612 / 2,110 | 9,358 / 2,564 | 5,635 / 1,637 | |
| Rear right | 2,714 / 1,266 | 2,859 / 896 | 2,589 / 553 | |
| Roof | 52,685 / 4,233 | 53,742 / 254 | 25,916 / 0 | Shop [off](../records/runs/engines/cabin-rain/shop-Roof-base.webp) · [on](../records/runs/engines/cabin-rain/shop-Roof-on.webp) |
| Hatch | 6,215 / 2,097 | 5,987 / 1,682 | 4,231 / 1,221 | Pier [off](../records/runs/engines/cabin-rain/pier-Hatch-base.webp) · [on](../records/runs/engines/cabin-rain/pier-Hatch-on.webp) |

The dark sky above the pier showed beads but no measurable displacement at night. At Moonbucks [half-open](../records/runs/engines/cabin-rain/shop-half-on.webp) gave 17,972 changed driver pixels, [open](../records/runs/engines/cabin-rain/shop-open-on.webp) zero and reclosed 42,261. Rear left stayed wet when the driver window opened. Fully open driver, outward lean, exterior, dry, forward roof and forward hatch controls each changed zero pixels at all three settings. [Looking inward](../records/runs/engines/cabin-rain/night-inward-on.webp) showed distant panes without changing the lower driver and display region. Fixed regions also check headrests, pillar and headliner. The camera cycled through all views and returned to the wet cabin.

[Front regression](../records/runs/engines/cabin-rain/front-pixels.json) retained 159 → 5 and 209 → 2 displaced pixels inside the sampled wiper stroke. Lower dash, mirror interior, pause and dry each gave zero. Both drivers kept the cockpit for [35 sill and 70 lean withdrawal frames](../records/runs/engines/cabin-rain/window_exit.log).

## Cost and reproduction

[Apple M2, Forward+, 1280 × 720, 2× MSAA](../records/runs/engines/cabin-rain/cabin-timings.json). Timings compare all six additional layers hidden and enabled with the front shader held constant. Each row uses off/on/on/off blocks of 20 warm-up and 60 measured post-draw wall intervals. The GPU timer returned zero. Small differences are within run variability. This does not measure driving performance, first activation or total cost against the previous binary.

| Pose | Additional calls / primitives | Off median / p95 ms | On median / p95 ms |
| --- | ---: | ---: | ---: |
| Shop driver | 3 / 172 | 8.095 / 9.364 | 8.074 / 9.338 |
| Shop roof | 2 / 170 | 8.079 / 9.330 | 8.384 / 9.162 |
| Pier night driver | 3 / 172 | 8.194 / 9.443 | 8.183 / 9.434 |
| Pier night roof | 2 / 170 | 8.338 / 11.019 | 8.448 / 10.530 |
| Shop dry | 0 / 0 | 8.301 / 8.778 | 8.373 / 8.829 |

Set BASE to an untouched generated project and GODOT to the tested editor. Use the existing Pillow environment. Run serially on the isolated Metal lane.

```sh
set -e
W=$(mktemp -d /tmp/CabinRain.XXXXXXXX)
P="$W/MalibuOne"
cp -cR "$BASE" "$P"
mkdir "$W/views"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$W")\"|" "$P/project.godot"
cp godot/malibu/{main.gd,scenery.gd,wipers.gd,window.gdshader,window_edge.gdshaderinc,windshield.gd,windshield.gdshader} "$P/"
git show c5abae3:godot/malibu/windshield.gdshader > "$P/rain_glass_base.gdshader"
for test in cabin_rain rain_glass window_exit; do
  "$GODOT" --path "$P" --audio-driver Dummy --rendering-driver metal \
    --script "$PWD/godot/tests/$test.gd" --quit-after 4000 -- --capture-trial "$W/views"
done
python3 godot/tests/cabin_rain.py "$W/views"
python3 godot/tests/rain_glass.py "$W/views"
```

The assembly coordinator owns combined timing, regression and packaging. No browser, build, real profile or release operations in this checkpoint.

## Assembled cabin rain · 02d517f

The [signed Mac package](../records/runs/engines/visual-parity/cabin-rain/SHA256.txt) passed strict signature verification and launched on Metal. [All 15 standard views](../records/runs/engines/visual-parity/cabin-rain/report.json) retained their draw and primitive counts. The [native suite](../records/runs/engines/visual-parity/cabin-rain/checks.log), [rendered exit](../records/runs/engines/visual-parity/cabin-rain/window_exit.log), [exterior checks](../records/runs/engines/visual-parity/cabin-rain/exterior_wiper_views.log) and [sampled drive](../records/runs/engines/visual-parity/cabin-rain/render.log) passed. The separate scene tests used the matching generated project. The original wiper capture test reported 12 live objects at shutdown. After muting its test environment and freeing the scene, [the repeat](../records/runs/engines/visual-parity/cabin-rain/repeat.log) exited cleanly.

The independent review cleared 02d517f. The coordinator's [combined pixel check](../records/runs/engines/visual-parity/cabin-rain/cabin-pixels.json) used the same runtime in a private project. All open-window and outward-lean comparisons stayed at zero. The shop exterior comparison reached five changed pixels and the dry control reached one, within the five-pixel allowance. Other sites were zero on those controls. This is a tight tolerance. The uniform night roof sky had visible beads but no measurable displacement. The [windshield check](../records/runs/engines/visual-parity/cabin-rain/pixels.json) retained the previous wiper clearing results.

The [travel probe](../godot/tests/rain_travel.gd) freezes lighting and car position, runs the rain simulation for 600 seconds at 10 m/s, then increases speed to 10.12 m/s for one tick. It samples every other pixel in each axis. Against the prior frame the [integrated update](../records/runs/engines/visual-parity/cabin-rain/rain_travel.log) changed 1,244 samples on the windshield versus 5,003 when rescaling the whole history. Roof counts were 1,676 versus 10,014. These are controlled motion comparisons, not ten minutes of real-time rendering.

With the normal render clock and two parked camera sequences, the [new wet medians](../records/runs/engines/visual-parity/cabin-rain/rain_timing.log) were 13.57 ms at the shop and 9.94 ms at the night pier against [13.72 and 9.88 ms](../records/runs/engines/visual-parity/cabin-rain/previous.log) previously. The [paired pane tests](../records/runs/engines/visual-parity/cabin-rain/cabin-timings.json) added two to three visible wet draw calls and no dry draws. These short wall-clock samples do not establish GPU cost or equal frame pacing.

For the optional silent demonstration, run [cabin_rain_reel.gd](../godot/tests/cabin_rain_reel.gd) with the Metal command above using an empty directory. Encode the 360 JPEGs at 30 fps. The scene advances by two simulation ticks per delivered frame.

The [continuous rainy drive](../records/runs/engines/visual-parity/cabin-rain/drive.log) reached the pier in 75.90 seconds with 72 automatic sweeps. Across 5,342 frames p95 was 17.01 ms, with three gaps above 100 ms and a 584 ms maximum. The [previous single drive](../records/runs/engines/visual-parity/rain-glass/drive.log) measured 16.31 ms, one gap and a 435 ms maximum. The new run is worse on those measures. The cause remains unproven. Browser cabin tests passed. No hosted workflows are configured.
