# Pacific sky fill and station lighting · 20 December 2026

This isolates the native environment and station lamps against the music build at `6ebc09a`. The [comparison sheet](../records/runs/engines/visual-light/poses.webp) has Three.js, previous Godot and updated Godot from left to right. Rows follow [the gallery](../godot/gallery.mjs). Vehicle lights, pavement material, terrain and imported material changes belong to the combined comparison. No camera, ocean shader, tone mapper, exposure, save or web changes here.

## Lighting model

[Pacific](../godot/malibu/pacific.gd) uses Godot’s ambient sky mode to sample the existing Pacific reflection map for diffuse light by surface orientation. The residual uniform term approximates the warm ground bounce in [environment.js](../src/environment.js). The sky fraction falls from 61% at clear midday toward 15% at sunset to limit orange spill. The sun retains the surveyed ridge mask and wavelength-dependent extinction. Lower direct energy, softer shadow filtering and lighter ambient occlusion ease highlight and contact contrast. Fog shifts from cooler daytime haze to a darker, less dense dusk and a blue night. The public `daylight` value is the existing 0–1 solar factor after each world update, independent of rain and direct visibility.

[Scenery](../godot/malibu/scenery.gd) keeps two shadowless lights per station. A broad downward spot replaces the omnidirectional canopy bulb, using the strip position from [services.js](../src/services.js) and warm white from [illumination.js](../src/illumination.js). The indoor lamp has shorter reach and gentler falloff. Both use the existing hour fade. Light levels, cone, haze and bounce are hand tuned. The model lacks local indirect reflections and occlusion between rooms. Reusing native lights and the [existing sky assets](godot-malibu-pacific.md) adds no new licence, runtime texture, extension or bake. The two source files grew by 861 bytes combined.

## Matched views

All 15 full-scene framebuffers passed the blank-frame and pose checks. Calls and primitives were identical per view. [Measurements](../records/runs/engines/visual-light/comparison.json) use the gallery browser WebPs, the earlier native repeat WebPs and candidate WebPs encoded at quality 90. Each RGB error is the mean absolute channel difference from the browser after box reduction to 80 × 45. Region means use Pillow L at 1280 × 720, on a 0–255 scale. Actor size, wave phase, compression, dashboard content and geometry still differ. These are tuning views.

| Pose | RGB error before → after | Region | Browser | Native before → after |
| --- | ---: | --- | ---: | ---: |
| Driver 14 h | 20.67 → 19.74 | Cabin | 86.91 | 99.68 → 95.31 |
| Café 14 h | 20.96 → 16.05 | Canopy | 99.66 | 138.12 → 102.17 |
| Café 21 h | 25.86 → 15.98 | Canopy | 71.01 | 126.32 → 69.20 |
| Carbon 11 h | 12.11 → 11.72 | Rocks | 46.65 | 64.58 → 60.02 |
| Pier 17.5 h | 11.20 → 9.58 | Ridge | 78.94 | 118.53 → 98.21 |
| Driver 21 h | 28.70 → 27.12 | Cabin | 45.77 | 9.08 → 9.49 |

The daylight canopy loses its cool grey cast. Night paving falls from 151.67 to 130.29 against 111.03. Day paving remains bright at 211.95 against 183.27, although pixels at 247 or above drop from 0.37% to 0.06%. Dark details remain a weakness. Day cabin pixels at 8 or below rise from 3.74% to 7.38%, and night canopy trim from 4.46% to 12.30%. The isolated night cabin stays dark at 81.57% near black. The pier ridge has stronger contrast than before, standard deviation 43.26 against 36.93 and browser 21.34. Carbon sand is now slightly too dark at 173.73 against 176.43.

## Cost and regression checks

Godot 4.7.2 Forward+ Metal on Apple M2, 1280 × 720, Dummy audio. [Shore test](../godot/tests/shore.gd) with the [two-phase reference](../records/runs/engines/shore/reference) passed at both sites. One serial run per version with 12 warm-up and 120 timed frames per pose, using static scenery and moving water. [Raw results](../records/runs/engines/visual-light/checks.json) are post-draw intervals including scheduling. These short samples exclude gameplay and cannot establish sustained frame rate or isolate GPU time. Texture memory stayed at 437,942,912 bytes.

| Pose | Median ms | p95 ms | Surf RGB error | Water | Sand |
| --- | ---: | ---: | ---: | ---: | ---: |
| Carbon | 8.180 → 8.182 | 9.015 → 8.995 | 4.17 → 5.41 | 5.56 → 5.38 | 4.83 → 6.00 |
| Pier | 12.915 → 13.227 | 13.495 → 13.803 | 4.31 → 4.68 | 4.15 → 4.15 | 2.94 → 3.23 |

The surf and sand regressions stay within the existing 12-code tolerance. The second-phase edge errors are 4.96 at Carbon and 4.47 at the pier.

All four [moving reverse tests](../godot/tests/parking_motion.gd) passed at the shop and pier in daylight and night rain. Guides, cadence and return to the map held. The existing reverse gain raised wet pier pavement contrast from 1.92 to 4.62 and lowered wet shop contrast from 6.28 to 5.78. First engagement took **684 ms** at the wet pier with zero new draw pipeline compilations reported. The other three trials took 19–29 ms. The [intermittent hitch](godot-parking-motion.md) remains unexplained.

## Repeat on an isolated fixture

Use a disposable clone of the music build’s generated project with a unique custom user directory. Keep the original untouched. Set PROJECT, GODOT and OUT to absolute paths, with OUT empty. Run from the repository root. Repeat the shore command before copying the candidate scripts for the control.

```sh
cp godot/tests/{visual_light,shore,parking_motion}.gd "$PROJECT/"
cp godot/malibu/{pacific,scenery}.gd "$PROJECT/"
"$GODOT" --headless --path "$PROJECT" --audio-driver Dummy --script res://visual_light.gd
mkdir "$OUT/gallery" "$OUT/shore"
"$GODOT" --path "$PROJECT" --audio-driver Dummy -- --capture "$OUT/gallery"
"$GODOT" --path "$PROJECT" --audio-driver Dummy --script res://shore.gd -- --capture "$OUT/shore" "$PWD/records/runs/engines/shore/reference"
for site in pier shop; do
  for light in rain day; do
    mkdir "$OUT/$site-$light"
    "$GODOT" --path "$PROJECT" --audio-driver Dummy --script res://parking_motion.gd -- --capture-trial "$OUT/$site-$light" "$site" "$light"
  done
done
```

The [headless check](../godot/tests/visual_light.gd) exercises the light cycle and overcast sky at two positions plus two independently rotated station fixtures. For the gallery, encode the PNGs as same-size WebPs and run the assembly’s `godot/tests/visual_parity.py` on the gallery directory. The sheet uses resized native PNGs and the browser images already in the repository. Full regression, combined measurements and packaging remain with assembly.
