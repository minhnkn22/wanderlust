# Malibu One mirror shadows

## What the retained frames show

The [14:00](../records/runs/malibu/roadside/after/15444-14-normal-driver.webp) and [21:00](../records/runs/malibu/roadside/after/15444-21-normal-driver.webp) browser references both show a sunlit road and verge in the mirrors. The [capture harness](../lab/terrainViews.mjs) resets simulation time to 12 for each pose, suppresses presentation during warmup and calls the real draw once. [The cabin](../src/interior.js) skips hidden views and [the scheduler](../src/mirrors.js) keys refresh to elapsed simulation time, visibility and aim. Equal timestamps and unchanged aim can retain a daytime texture across an hour change. This explains the images, though the original draw requests were not logged. Matching that brightness at night would conceal the real weather and headlights.

Mean display luma (0–255, Pillow L, half-open boxes at 1280 × 720) from the browser WebPs above and b42c824 lossless driver PNGs in `views`.

| Interior box | Browser 14 | Browser 21 | Native 14 | Native 21 |
| --- | ---: | ---: | ---: | ---: |
| Center (406,204)–(485,230) | 112.6 | 123.1 | 153.8 | 7.6 |
| Right (857,434)–(912,460) | 146.1 | 148.2 | 156.1 | 6.5 |

There is also real shadow loss. I sampled the retained b42c824 `glass/*-off-raw.png` rear textures and matching `*-off.png` seat frames using the [probe](../godot/tests/mirror_night.gd) grid. Median raw → displayed luma by source band, ignoring groups smaller than 12 points.

| Lens | Shop 11:00, ≥46 | Rainy pier 22:00, 5–17 | Rainy pier 22:00, 18–45 |
| --- | ---: | ---: | ---: |
| Left | 168 → 172 | 14.6 → 16.4 | 22.3 → 22.1 |
| Center | 161 → 177.9 | 12.6 → 3.2 | 25.8 → 15 |
| Right | 148.5 → 142.4 | 10 → 2.9 | 30.2 → 18.5 |

The left window already contributes light (3.1 → 12.4 in the lowest band). The paired test therefore measures change from the same seat and rear texture. A nearest-pixel probe can include different subpixel details on the small angled panes.

## Color path and change

[Three.js](../src/film.js) samples the rear target in the scene before the main film pass. Native Forward+ renders the shared [Pacific environment](../godot/malibu/pacific.gd) through ACES to each SDR viewport. The glass sampler's `source_color` decodes sRGB into linear values. It cannot undo the earlier tone mapping. Even unshaded glass passes through the eye's ACES curve again. Removing the decode would feed encoded values into linear lighting and change the whole daylight range.

The [shader](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/mirror.gdshader) compensates only the dark part of that second curve. For a decoded channel x the added term is `(1 − daylight) × x × max(0, 0.045 − x) / (0.01 + 3x)`. This hand fit keeps zero fixed and stops around sRGB 60. The [rig](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/mirrors.gd) takes daylight at refresh so staggered samples keep their own correction. The original tint, curvature, border, one filtered sample and three 320-wide targets remain. No extra passes, global lighting changes, art or dependencies.

I checked the neutral response against the embedded `tonemap_aces` in Godot 4.7.2 ed1daf0bf (1.8 bias, night exposure 1.22 and white 5). For sRGB 10, 20, 30 the modeled second pass gives 1.7, 7.3, 17.5 before and 12.1, 21.6, 30.1 after. A 65,536-point linear sweep at quarter daylight intervals stayed monotone and unchanged above the cutoff and in daylight. These are estimates. Colored lights, window glass, fog, bloom and texture filtering affect actual seat pixels. Detail already clipped in the rear target cannot be recovered.

## Verification

[Headless checks](../records/runs/engines/mirror-night/headless.log) passed for three lenses at both sites and hours, plus the separate [glass](godot-mirror-glass.md) and [dip](godot-mirror-dip.md) regressions. Feeding the same retained pier images into both sides of the comparison correctly failed both shadow gain checks on each pane. No new rendered frames or timings were collected here.

Run from the checkout on an isolated copy. For assembly use the integrated project and omit the source overlay.

```sh
set -eu
GODOT=$(source /tmp/visual-stage-env && printf '%s' "$GODOT")
stage=$(mktemp -d /tmp/MirrorNight.XXXXXX)
project="$stage/MalibuOne"
cp -cR /tmp/MalibuVisual.hXISOW/release-b42c824/MalibuOne "$project"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$stage")\"|" "$project/project.godot"
cp godot/malibu/{main.gd,mirrors.gd,mirror.gdshader} "$project/"
for test in mirror_night mirror_glass mirror_dip; do
  "$GODOT" --headless --audio-driver Dummy --path "$project" \
    --script "$PWD/godot/tests/$test.gd" -- --capture-trial
done
```

Coordinator Metal check, using a separate output folder because the shared runner writes `glass.json`.

```sh
mkdir "$stage/night"
"$GODOT" --rendering-driver metal --audio-driver Dummy --path "$project" \
  --script "$PWD/godot/tests/mirror_night.gd" -- --capture-trial "$stage/night"
```

Inspect the 14:00 and 21:00 shop and rainy pier triplets. Each has a rear PNG (`-raw`), the normal seat PNG and the same seat with correction disabled (`-control`). The rear bytes must remain identical. The test projects an inset 41 × 21 grid through the actual lens geometry and curved UVs, skipping the center stem. It checks daylight change ≤2 levels, night median gains between 2 and 18 for populated shadow bands, gain below 6 for near-black samples and at least half the source separation between populated shadow bands. Inspect lane markings, trees, lamps and the left window for color shifts. Also compare the normal fixed driver captures against b42c824 for daylight stability. Readbacks preclude timing claims.

## Assembled Metal check

On Apple M2, 1280 × 720, the [combined scene probe](../records/runs/engines/visual-parity/night/glass.json) passed all 12 cases with matched raw textures. The six daylight comparisons had zero maximum sampled change. At the rainy pier the centre shadow band measured 27.2 in the raw feed, 15.6 in the control and 28.6 after correction. The right mirror's corresponding medians were 30.9, 19.3 and 31.3. The left pane is also affected by the lit side window, so it reads brighter than the raw feed. At the pier its shadow band measured 22.8 raw, 22.1 control and 32.1 corrected. This is a remaining difference.

The controls below disable the night correction on one mirror in the same frame. They are not captures of a separate build. Raw rear images precede the mirror flip and curvature.

| Pose | Rear | Control | Corrected |
| --- | --- | --- | --- |
| Rainy pier, centre | [Raw](../records/runs/engines/visual-parity/night/pier-rain-21-center-raw.png) | [Off](../records/runs/engines/visual-parity/night/pier-rain-21-center-control.webp) | [On](../records/runs/engines/visual-parity/night/pier-rain-21-center.webp) |
| Rainy pier, right | [Raw](../records/runs/engines/visual-parity/night/pier-rain-21-right-raw.png) | [Off](../records/runs/engines/visual-parity/night/pier-rain-21-right-control.webp) | [On](../records/runs/engines/visual-parity/night/pier-rain-21-right.webp) |
| Moonbucks, left | [Raw](../records/runs/engines/visual-parity/night/shop-21-left-raw.png) | [Off](../records/runs/engines/visual-parity/night/shop-21-left-control.webp) | [On](../records/runs/engines/visual-parity/night/shop-21-left.webp) |
