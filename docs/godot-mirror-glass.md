# Malibu One mirror glass

The [browser](../src/mirrors.js) tests each mesh against the eye frustum. The native rig used to stop refreshing as soon as its center left the screen. In [the same six reversing trials](../records/runs/engines/mirror-glass/head.log) the old scheduler issued zero requests for the partially visible mirror in twelve frames. The [new scheduler](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/mirrors.gd) issued five, including the first frame back. These are headless requests. Metal image quality and cost still need verification.

## Geometry and budget

The [baked rig](../godot/bake.js) already supplies the mounted center, span, toe and separate camera aim. Godot supplies the six camera planes. For each plane, project the pane's horizontal and vertical half-axes onto its normal and add their absolute lengths. Only a center farther outside than that extent rules out the pane. This conservative test can include a clipped corner or an occluded mirror. It covers the entire glass without a pixel readback.

A returning pane takes priority over the normal rotating slot. Simultaneous arrivals wait their turn. Stable views retain one slot per lens every three frames, with offscreen slots skipped. Normal updates request at most one mirror, exterior updates none. Cuts, cockpit return and fixed captures still request all three. The [existing tilt](godot-mirror-dip.md), opt-out, lens positions, camera masks, resolution and trip format are unchanged.

The 954-byte [shader](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/mirror.gdshader) adapts the original rounded cutout, border, UV curvature (0.175 door, 0.025 center), cool tint and highlight compression. The baked quad already reverses U. Sampling inverts only V as in the prior native material. To protect dark reflections, the tint, vignette and compression fade in between 0.05 and 0.45 linear luminance. These thresholds are a native tuning choice. The border is independent. One filtered sample per surviving fragment uses the same three rear textures. No extra render targets, art, dependencies or changes to the browser.

## Reproduce

Use a disposable copy of a generated project with the shipped 1280 × 720 settings. The [full-scene test](../godot/tests/mirror_glass.gd) needs all scenery. Run it separately from the minimal native suite. For the isolated trial on the Mac, start at the checkout root.

```sh
set -eu
source /tmp/visual-stage-env
stage=$(mktemp -d /tmp/MirrorGlass.XXXXXX)
project="$stage/MalibuOne"
cp -cR /tmp/MalibuVisual.hXISOW/release-c31f636/MalibuOne "$project"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$stage")\"|" "$project/project.godot"
cp godot/malibu/{main.gd,mirrors.gd,mirror.gdshader} "$project/"
for test in mirror_glass mirror_dip; do
  "$GODOT" --headless --audio-driver Dummy --path "$project" \
    --script "$PWD/godot/tests/$test.gd" -- --capture-trial
done
```

For assembly, use a fresh clone of the assembled project and its merged main script. The normal build includes the new shader automatically. Keep the unique user directory and capture flag. The test checks the actual baked vertices, UV orientation, viewport bindings and car-relative camera rays at Moonbucks by day and at the pier in night rain. It steers in reverse while panning across all three panes, verifies a point inside the glass remains visible with its center outside, repeats at the bottom edge and checks exterior and cockpit return.

On the coordinator's Metal lane, run the same script with an output directory.

```sh
mkdir "$stage/views"
"$GODOT" --path "$project" --rendering-driver metal --audio-driver Dummy \
  --script "$PWD/godot/tests/mirror_glass.gd" -- --capture-trial "$stage/views"
```

Compare each seat PNG with its matching `-raw.png` rear texture. Check `edge` against `moving` for motion, then `reverse` against `off` for the curb, upright image, mirrored horizontal detail and unchanged center aim. Inspect the border and night shadows. The report in `glass.json` gives projected glass centers in pixels, camera angles and whole-frame calls and primitives. The last two poses are cuts. Image readbacks make this run unsuitable for timing.

## Assembly checkpoint

The [coordinator rerun](../records/runs/engines/mirror-glass/assembly.log) used the actual c31f636 world, the integrated main script, mirror controller and glass shader in a separate 1280 × 720 project. All six edge cases issued five requests per twelve moving frames. Straight-ahead reversing still issued eight total per twelve frames across all lenses. These scenarios use different head angles. The browser cabin optics lab passed without opening a browser.

## Combined Metal checks

The [full-scene run](../records/runs/engines/visual-parity/cabin/mirror_glass.log) with the updated cabin verified five refreshes per twelve moving frames for every partial lens. The [frame report](../records/runs/engines/visual-parity/cabin/glass.json) records the offscreen centre and camera angles. See [daytime centre](../records/runs/engines/visual-parity/cabin/shop-center-reverse.webp), [left mirror](../records/runs/engines/visual-parity/cabin/shop-left-reverse.webp) and [rainy pier](../records/runs/engines/visual-parity/cabin/pier-night-rain-right-reverse.webp). The night reflections are still dark. This test does not measure mirror-specific GPU time.
