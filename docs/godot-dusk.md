# Dusk hand-over study · 22 December 2026

Status: local candidate on `feat/dusk-study`, based on `7eb0c83`. CPU only. Nothing here was rendered. Not pushed, not packaged, not reviewed. The engine pin check fails on purpose until the addon change lands upstream.

## The measurement

The [window light sweep](../records/runs/engines/window-light/pixels.txt) holds one camera in front of the generic house and steps the clock a tenth of an hour at a time. The mean of the picture, out of 255, goes 86.1, 79.0, 51.8, 37.9, 32.1 from 18.1 to 18.5. A third of the picture's brightness goes between 18.2 and 18.3. The game clock runs 0.1 hour in 18 seconds, so that is one 18-second stretch of play.

## What it is

Not a step. A real fall, made steeper by an art curve. Three findings, each from [anka_dusk.gd](../godot/tests/anka_dusk.gd) run headless on the vendored light rig. Output in [dusk.log](../records/runs/engines/dusk-study/dusk.log).

1. **No discontinuity.** Sampled every hundredth of an hour, no single sample holds more than 26 % of the fall in its tenth of an hour. An even fall gives 10 % and a step nearly 100 %.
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

Malibu's adapter asks for 2. `--legacy-dusk` restores 1 for matched captures, in the manner of `--no-window-light`.

What the model predicts for the coast: the steepest tenth of an hour for sky-lit surfaces goes from 2.59 times to 1.77 times, while the sky in that tenth falls 1.97 times. Surfaces now fall 0.86 times as fast as the sky at worst, was 1.69. The hand-over spans 2.97° of sun, was 1.79°. North: 1.92 to 1.37 times, 3.13 to 1.55, 1.41° to 2.77°.

What does not change, checked sample by sample in both regions: sun energy and colour, sky radiance, exposure gain, everything while `day` is 1 or 0, and the whole fall from sunset to night. The sunset is not flattened. The sky will still fall about 1.9 times between 18.2 and 18.3 and the picture will still darken quickly there. The candidate removes what the hand-over added.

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

Nothing was rendered. The native suite, `visual_light`, the production build and `npm test` were not run. `node godot/engine.mjs` fails with "Engine snapshot changed", as it must.

1. Repeat the 21-frame dusk sweep from [poses.json](../records/runs/engines/window-light/poses.json) with and without `--legacy-dusk`, under low memory pressure, through `verify_views.py`. Expect the 18.2 to 18.3 step in the mean to shrink and the 18.3 to 18.5 frames to brighten. If the step does not shrink, the cause is in the sky, water or tone curve and this candidate should be dropped.
2. Confirm 14:00 and 21:00 views are pixel-identical with and without the flag.
3. Look at 18.2 to 18.5 for the fill's colour against the sky, for surfaces that now look too bright under a dark sky, and for the later stars and moon.
4. Run the walking and driving dusk passes for steps in motion.
5. Run `visual_light` in both modes and the native suite on a generated project. `visual_light` asserts twilight and night states that the candidate should still meet. This was not run.
6. If it holds: land the rig change in Anka World, refresh the pin, and decide there whether 2 becomes the default.

## Sources

Twilight boundaries: US Naval Observatory, [rise, set and twilight definitions](https://aa.usno.navy.mil/faq/RST_defs). The illuminance figures, near 400 lux at sunset and near 0.3 footcandle at the end of civil twilight, are a recalled figure and a search summary. Neither was traced to its publisher. They support "about two decades" and nothing finer. The test's band is 1 to 3.5 decades.
