# Dusk hand-over study · 22 December 2026

Experimental profile in Atum World 8e95533, based on Wanderlust 7eb0c83. The game still uses the original curve by default. The CPU model and the fixed-camera measurements below are separate.

## Fixed camera on Metal

The [seven paired views](../records/runs/engines/dusk-study/fixed.log) show a smaller peak six-minute luma fall from 18:12 to 18:18, 27.78 to 21.22 out of 255. The preceding fall grows from 7.31 to 13.35. The trial moves part of the fade earlier. Both afternoon and night controls match exactly. These are display values at one house, not physical illuminance. The first motion run failed the renderer log check. The [repeat](../records/runs/engines/dusk-study/README.md) completed both profiles but failed the exact night controls. Keep the original curve active.

For the fixed experiment use a fresh output directory and the same two commands below with `--only house-14,house-21,sweep-07,sweep-08,sweep-09,sweep-10,sweep-11` after `--advance-dusk`. Run `python3 -B godot/tests/dusk_fixed.py "$OUT"` on that subset. The full comparison still requires all 489 frames per profile.

## The measurement

The [window light sweep](../records/runs/engines/window-light/pixels.txt) holds one camera in front of the generic house and steps the clock a tenth of an hour at a time. The mean of the picture, out of 255, goes 86.1, 79.0, 51.8, 37.9, 32.1 from 18.1 to 18.5. A third of the picture's brightness goes between 18.2 and 18.3. The game clock runs 0.1 hour in 18 seconds, so that is one 18-second stretch of play.

## What it is

The CPU samples suggest that the ambient blend amplifies a rapid decline in modelled sky light. The recorded frames alone cannot isolate the cause.

1. **Sample spacing.** At 1.8 seconds of play per sample the largest share of a six-minute fall was 26% for the baseline and 29% for the experiment. Neither series establishes continuity between samples.
2. **The physics is steep and about right.** Malibu runs the equinox path, so the sun sets at 18.0 and stands 2.5° below the horizon at 18.2 and 3.7° below at 18.3. That is civil twilight. The model's light on level ground falls 2.28 decades from sunset to −6°, against a reference near 2. Between 18.2 and 18.3 it falls 3.5 times. Exposure follows half of that in log terms, so the sky as shown falls 1.9 times. That part is a sunset doing what sunsets do and is left alone.
3. **The hand-over to night adds to it.** The rig moves from day to night settings on a `day` value. It was a smoothstep on a linear light meter between 2 and 400 times `night_meter`. Twilight falls by a near-constant factor per degree, so on a linear meter 80 % of the change happens between −1.7° and −3.5° of sun, which is 18.13 to 18.28. In that window the sky's share of ambient light falls from 0.86 to about 0.1 while the sky is still a third as bright as at sunset. Sky-lit surfaces lose light 1.7 times as fast as the sky lighting them. On the second region it is 3.1 times.

A second effect sits inside the third. Ambient light is `energy × (contribution × sky + (1 − contribution) × fill)`. The rig blended `energy` and `contribution` separately. Their product for the uniform fill is 0.14 by day, 0.13 at night and 0.30 halfway. The fill swells to 2.15 times either end and then collapses in the same tenth of an hour.

| Hour | Sun | Measured picture | Model sky as shown | Model ambient, was | Model ambient, candidate |
| --- | --- | --- | --- | --- | --- |
| 18.0 | 0.0° | 95.5 | 0.328 | 0.370 | 0.370 |
| 18.1 | −1.2° | 86.1 | 0.257 | 0.309 | 0.309 |
| 18.2 | −2.5° | 79.0 | 0.180 | 0.208 | 0.234 |
| 18.3 | −3.7° | 51.8 | 0.097 | 0.080 | 0.137 |
| 18.4 | −5.0° | 37.9 | 0.047 | 0.062 | 0.082 |
| 18.5 | −6.2° | 32.1 | 0.018 | 0.061 | 0.062 |
| 18.6 | −7.5° | 30.0 | 0.004 | 0.061 | 0.061 |

The measured column is 8-bit after the tone curve, with lamps, water and cloud in view. The model columns are linear display radiance of a cloudless mean sky and of a white surface that sees only that sky. The columns agree on where the steepest tenth is. They are not the same quantity and no fit was attempted.

## What was ruled out

- **Regional data.** The surveyed ridge line only scales direct sun, which is zero from 18.05. The marine layer is a morning term and is zero in the west. The sweep camera's latitude offset is 58 m.
- **Malibu's hour curves.** Lamp and rock fill ramps in `scenery.gd` run 16.8 to 19.2 and 17.5 to 19.0. Pacific's own `day` runs from +4.9° to −10.8° of sun. None moves more than a few percent in a tenth of an hour.
- **Solar geometry.** `sun_direction` matches the legacy equinox form in the existing test. Declination is always zero, which is why December plays as an equinox. That is a known simplification, not this defect.
- **The cached solve.** The rig recomputes when the sine of elevation moves 0.0004, about three times a second at dusk, each worth about 1.4 % of sky. Small and even.

## A smaller finding, not fixed

The model sky itself falls unevenly from one sample to the next: one hundredth of an hour takes up to 1.6 times its neighbours' mean on the coast and 2.0 times in the north. The cause is read from the code, not isolated: 24 ray steps cross into the planet's shadow one at a time. The GPU table uses the same model, so any fix belongs in both and needs a renderer. Left alone and recorded.

## The candidate

Profile key `twilight` in the vendored [light_rig.gd](../godot/malibu/addons/anka_world/lighting/light_rig.gd). 1 is the old hand-over and stays the addon default, so every existing profile is unchanged. 2 does two things:

- `day` is a smoothstep on the logarithm of the same meter between the same two limits. Day still ends and night still begins at the same light levels.
- The sky's share and the fill are blended as products and converted back to the two Environment settings. Both ends are unchanged.

**Adopted on 23 December 2026.** Malibu now sets `twilight` to 2 and the `--twilight-study` argument is gone. The rest of this page records the comparison as it was planned.

What the model predicts for the coast: the steepest tenth of an hour for sky-lit surfaces goes from 2.59 times to 1.77 times, while the sky in that tenth falls 1.97 times. Surfaces now fall 0.86 times as fast as the sky at worst, was 1.69. The hand-over spans 2.97° of sun, was 1.79°. North: 1.92 to 1.37 times, 3.13 to 1.55, 1.41° to 2.77°.

The two regions match on direct sun, model skylight and adaptation gain. This comparison excludes moonlight, stars, clouds and final exposure trim. Either curve reaching an endpoint alone now fails the test. The total modelled ambient fall is unchanged.

Side effects to judge by eye, because `day` also drives them: the fill's change from warm to cool, the exposure trim, moonlight, the moon's disc, stars and night glow all arrive later. At 18.3 stars were at 95 % and are now at 30 %. Whether that reads better is inferred from the first stars being a late civil twilight sight. It was not looked at.

## Reuse

Reused: the rig, the atmosphere model, both regions of `anka_lighting.gd`, the `--no-window-light` pattern, the window light sweep poses. New: one profile key, about twenty lines in the rig, one line in Malibu's adapter, one test. Nothing is Malibu-specific in the shared change. No asset, dependency or data file was added.

## Reproduction

```sh
RUN=$(mktemp -d)
cp -R godot/malibu/addons "$RUN/addons" && mkdir "$RUN/tests"
cp godot/tests/anka_dusk.gd godot/tests/anka_lighting.gd "$RUN/tests/"
printf '[application]\nconfig/name="dusk"\n' > "$RUN/project.godot"
for t in anka_dusk anka_lighting; do
  "$GODOT" --headless --path "$RUN" --audio-driver Dummy --script "res://tests/$t.gd"
done
```

About two seconds, no GPU. `anka_dusk` is also entered in `godot/check.mjs` after `anka_lighting`.

## Not verified, and the Metal checks owed

Both curves passed headless visual_light in standard and Economy settings on an isolated copy of the generated project. The standalone engine suite and the regional CPU tests passed. The complete game suite, build and rendered comparisons are outstanding.

1. Run the architecture capture below. Compare the two report.json files and corresponding PNGs at identical eye positions, hours and FOV. Reject blank images and Metal errors. Check whether the fall from 18.2 to 18.3 shrinks. The standard verify_views.py expects a different record format.
2. Confirm 14:00 and 21:00 views are pixel-identical with and without the flag.
3. Look at 18.2 to 18.5 for the fill's colour against the sky, for surfaces that now look too bright under a dark sky, and for the later stars and moon.
4. Inspect both advancing passes for sudden changes. Each samples 181 frames at 0.1 seconds of play per frame. This does not test display-rate shimmer. Use a freshly generated project, isolated home and new output directory.

```sh
for mode in baseline trial; do
  mkdir -p "$OUT/$mode" "$OUT/home-$mode"
  cp records/runs/engines/window-light/poses.json "$OUT/$mode/"
  set --
  if [ "$mode" = trial ]; then set -- --twilight-study; fi
  HOME="$OUT/home-$mode" "$GODOT" --audio-driver Dummy --path "$PROJECT" \
    --script "$PWD/godot/tests/architecture_views.gd" -- --capture-trial "$OUT/$mode" \
    --offscreen --advance-dusk "$@" -NSAppSleepDisabled YES >"$OUT/$mode.log" 2>&1 || exit 1
  if grep -E 'ERROR:|timeout waiting for fence' "$OUT/$mode.log"; then exit 1; fi
done
python3 -B godot/tests/dusk_pair.py "$OUT"
```

The checker expects 489 images per run. It rejects stale clocks, unmatched cameras, duplicate profiles, blank images, renderer errors and changed day or night controls. It reports the largest whole-frame luma change during each pass for manual inspection. This measure includes camera motion and cannot establish smoothness by itself. Run `python3 -B godot/tests/dusk_pair_test.py` for the CPU checks.

5. Run the full native suite on the regenerated project.
6. Assess the default only after reviewing the matched images and motion.

## Sources

The [US Naval Observatory](https://aa.usno.navy.mil/faq/RST_defs) defines twilight boundaries. The broad illuminance band in the diagnostic is a heuristic, not a local measurement.
