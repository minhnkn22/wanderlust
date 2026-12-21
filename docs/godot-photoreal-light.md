# Native sunlight, sky, dusk and air · 21 December 2026

Milestone M2 for the Godot build of Malibu. One clear-sky model now drives the sun's colour and strength, the sky, ambient light, exposure, the colour of distant air, water reflections and wet sand. The browser game is a historical reference only. The goal is what the coast looks like and what a camera would record.

[Before and after](../records/runs/engines/photoreal-light/before-after.webp) pairs ten of the 15 standard views with the previous build at `aa1226e`. The [lighting study](../records/runs/engines/photoreal-light/study.webp) follows one afternoon into night: 16:30, 17:30, 17:51, 18:03, 18:15 and 18:30 looking west, then morning mist, noon, golden hour, dusk, night and rain along the road. All frames are Godot 4.7.2 Forward+ on Metal, Apple M2, 1280 × 720.

## What changed in the picture

- The sky is computed for the hour. Midday is a deep blue that pales to the horizon. A low sun whitens and then warms the air around it. After sunset the horizon keeps an orange band under a blue zenith, the planet's shadow rises opposite, and the stars and moon come out as exposure opens.
- Sunlight reddens and dims by the air it crosses. Shadows lengthen and stay blue-filled from the sky. The sun no longer changes colour by a hand-written ramp.
- The photographed fair-weather clouds are relit: white at noon, gold-rimmed toward a low sun, pink then slate after sunset, dark against the moonlit sky.
- Distant buildings, headlands and the sea fade into the sky that is actually behind them, so the haze is warm toward a low sun and blue away from it.
- Water and wet sand mirror that same sky. The sun path on the sea takes the sun's colour.
- Exposure adapts. Dusk and night keep detail without washing out lamps and windows.
- Rain is a cool grey deck with the same exposure rule, and the mist under it closes the horizon.

## How it is built

Reusable code is in [the lighting addon](../godot/malibu/addons/anka_world/lighting/README.md), which has no reference to this game, its data or JavaScript and is meant to be published with the shared engine. Malibu keeps its numbers and its adapter in [pacific.gd](../godot/malibu/pacific.gd).

| Layer | Where | What it owns |
| --- | --- | --- |
| Shared model | `atmosphere.gd`, `sky_lut.gdshader` | Rayleigh, aerosol and ozone scattering with a planet shadow. The same equations on the CPU for light and tests, and on the GPU for a 192 × 48 sky table |
| Shared rig | `light_rig.gd`, `sky.gdshaderinc`, `sky.gdshader` | Sun, Environment, Sky, exposure, moon, stars, cloud decks, aerial perspective and the uniforms other shaders read |
| Region data | `LIGHT`, `CLOUD_FRAME`, `STORM_FRAME` in `pacific.gd` | Aerosol depth, marine-layer strength, cloud height, moon, overcast tint, where the horizon lies in each photograph |
| Region adapter | The rest of `pacific.gd`, `ground.gdshader` | Latitude and hour to sun direction, ridge shadow, marine layer, rain to cover, far ocean and surveyed ridge lines in the sky, water and wet-sand hookup |

The public surface of `pacific.gd` is unchanged: `env`, `sun`, `sky`, `water`, `ranges`, `terrain`, `daylight`, `marine`, `sun_access`, `sky_stamp`, `clock`, `update_world`, `setup`, `set_muted`. `daylight` keeps its old formula because lamps, windows and vehicle lights key off it. Saves hold nothing about lighting and are untouched.

The PAC1 pack is still compiled from the browser sources by `godot/pacific.mjs` and was not changed. At load the adapter replaces the pack's panorama lookup and far-water colour in the water shader, and the haze colour in the relief shader, with calls into the shared sky. If a pack lacks the expected lines the adapter leaves that shader alone, warns, and the old look remains for that surface. `native_water` and `native_ranges` report which path is live. The pack's own sky shader and three of its four panoramas are no longer used at runtime. The daytime panorama and the storm panorama remain as cloud decks.

`ground.gdshader` is a template. The build regenerates the project's copy, so an existing generated project needs a rebuild to get the mirrored wet sand.

## Reuse review

| Option | Decision |
| --- | --- |
| Godot `PhysicalSkyMaterial` | Not used. Single analytic daylight fit with no ozone, planet shadow or twilight, no cloud layer, and nothing a water or terrain shader can sample |
| Godot `ProceduralSkyMaterial` | Not used. Colour ramps, which is what this replaces |
| Godot volumetric fog | Deferred. It would give light shafts, but its cost on the 8 GB M2 was not measured in this pass |
| Godot `fog_aerial_perspective`, AgX tone mapping, sky ambient and reflection, glow, SSAO, SSIL, SSR, cascaded shadows | Used as they are |
| Third-party sky addons | Not evaluated. The assignment excluded new dependencies and downloads |
| Existing PAC1 panoramas, ridge survey, water, relief and ground shaders | Reused. Only the lines that chose a sky colour were replaced |

Nothing was downloaded and no asset was added.

## Measured, inferred and invented

- Measured or surveyed, as before: latitude, the 71-row ridge skyline, the photographed panoramas, tide and beach maps.
- Published constants, written from memory of the usual sea-level values and not rechecked against a source in this run: Rayleigh and ozone coefficients, scale heights of 8 km and 1.2 km, planet radius.
- Inferred: aerosol optical depth 0.085 for clean Pacific air, cloud base 1,700 m, marine-layer extinction 0.3 per km. A measured aerosol depth for the season would be the first thing to replace.
- Invented and tuned by eye against the captures: exposure adaptation 0.5, AgX white and contrast, solar disc at 60 times a sunlit white surface, moon position and brightness, star density, cloud keying thresholds, overcast transmission, the water gain that hands PAC1's unlit foam over to its moonlit tint, the fog density formula (kept from the previous build), the second-order scattering term.
- The sun still follows an equinox path. `sun_direction` accepts a declination, but the game has no date.

## Verification

Evidence is in [records/runs/engines/photoreal-light](../records/runs/engines/photoreal-light). Every Metal run used an APFS clone of the retained `aa1226e` project with an isolated HOME, the candidate `pacific.gd` and addon, and the ground shader that `godot/pacific.mjs` generates from the new template (byte-identical to the copy tested). No real save was opened.

| Check | Result |
| --- | --- |
| `anka_lighting.gd`, headless, addon only | Pass. Source independence, solar geometry against the old formula, sky colour and ratios, 24 hours of two data-only regions (34° N equinox, 64° N winter with a different profile), weather, table refresh, bound materials |
| `anka_lighting_views.gd`, Metal, empty project with only the addon | Pass. [Twelve frames](../records/runs/engines/photoreal-light/addon-regions.webp) of both regions with generated cloud decks |
| `visual_light.gd`, default and `--economy` | Pass. Rewritten for the new contract. Also passes against the pack regenerated from this commit |
| 15 standard views, `--capture` | 15 of 15, no shader errors. [Sheet](../records/runs/engines/photoreal-light/standard.webp) |
| 22 study views | 22 of 22, no shader errors. [View list](../records/runs/engines/photoreal-light/study-views.json) |
| Six views with `--economy` | 6 of 6. [Sheet](../records/runs/engines/photoreal-light/economy.webp) |
| Six views with the pack regenerated from this commit | 6 of 6, within 0.15 of 255 of the retained pack |
| `vehicle_lights`, `interior_light`, `lamp_glow`, `coast_access`, `gameplay`, `home`, `resume write` and `read`, `materials` | Pass, headless. [Log](../records/runs/engines/photoreal-light/checks.log) |
| `driver_light.gd`, Metal | Pass |
| `ridge_visibility.gd`, Metal | Exits 1 on the candidate and on the untouched baseline project with the same counts in the failing columns. Not caused by this change and not investigated further |
| `shore.gd`, Metal | Historical comparison only. Native replay passed. The initial browser comparison failed: 16 to 56 against a limit of 12. Motion checks hold. Draw calls and primitives are unchanged. [Log](../records/runs/engines/photoreal-light/shore.log) |

The initial study preceded the native build and 44-entry regression run. See the integrated results below.

### Frame intervals

`visual_timing.gd`, median milliseconds, parked camera, live rendering. Two passes of the default mode and one of economy, alternating builds. An unrelated Godot process from another task was running on the machine throughout, so treat these as matched comparisons and not as frame-rate claims.

| View | Before | After | Economy before | Economy after |
| --- | ---: | ---: | ---: | ---: |
| Driver 14 h | 19.7, 19.6 | 20.0, 19.9 | 17.8 | 18.4 |
| Driver 21 h | 15.9, 15.6 | 16.1, 16.4 | 14.8 | 14.8 |
| Pier 17.5 h | 17.4, 15.9 | 16.7, 16.9 | 14.6 | 15.9 |
| Carbon 11 h | 12.0, 11.7 | 12.5, 12.9 | 9.8 | 11.1 |

The first candidate cost 3.5 ms more in the driver's seat. Its sky shader read `POSITION`, and Godot rebuilds the radiance cubemap every frame the camera moves when a sky shader does that. Eye height is now a uniform set with the other sky uniforms. The remaining 0.3 to 1.3 ms is the sky and reflection lookups. Solving the model on the CPU happens only when the sun, haze or cover has moved. Its skylight estimate, the largest part, measured 0.52 ms.

## Integration checklist at handoff (superseded below)

1. `godot/check.mjs` builds its run directory by hand. Copy `godot/malibu/addons` to `addons` at the root of that directory, or every test that loads `pacific.gd` fails to find `res://addons/anka_world/lighting/`. `godot/build.mjs` already copies `godot/malibu` recursively.
2. Add `anka_lighting` to the headless list. `anka_lighting_views` needs a renderer and an output directory.
3. Decide what `shore.gd` should compare against. Its browser frames no longer describe the intended look.
4. `docs/native-light.md`, `docs/godot-visual-light.md`, the README, PROJECT_STATE and DEVELOPMENT_LOG still describe the previous lighting. They were outside this assignment.
5. Godot exits 0 when a test script fails to parse. A runner should also look for `SCRIPT ERROR` in the output, as `check.mjs` already does.

## Limits

- No light shafts or volumetric fog. Fog is still exponential with an art-directed density. Only its colour is physical.
- Clouds are one photographed deck, relit. They do not shadow the ground, change shape or thicken toward rain, and their shading was baked at the hour of the photograph.
- The moon is fixed in the sky and always full. Stars are procedural.
- Water, relief and ground remain browser-derived shaders adapted at load. Foam and swash are unlit and follow the light through one solved gain, which is weakest in deep twilight.
- AgX changes the overall grade, including interiors and night lamps that were tuned under ACES. The café interior and night forecourt were checked in the standard views and not retuned.
- Rain and marine layer are the only weather. There is no partial cloud control beyond the photograph.
- Only an M2 was measured. No frame-rate claim, and no claim about other GPUs or the exported app.
- The second region is a test fixture, not a playable place.

## Integrated candidate

Anka World 8ac3f69 supplies the native lighting addon. Both standalone
fixtures passed. The isolated terrain compiler also needs its own copy
of the addon. The first run reported a missing include, now staged.
The first signed Mac capture saved 15 files but only 14 valid images. The coast frame was entirely black. The first successful repeat supplies packaged.json and the replacement coast image. The first two warnings in the headless visual tests
deliberately exercise a legacy pack. No pack fallback was seen on launch.

The original browser colour errors are retained in shore.log. The new
shore-native directory records the two AgX poses and later wave phases
from the integrated render for future regression checks. The numerical
tolerances and wave motion bounds are unchanged. This tests repeatability,
not absolute fidelity. The old low_sun.py rail contrast check still fails
(19.8 vs 45 minimum). Forecourt contrast is 36.3 vs 30 minimum. The direct shadow control below separates actual occlusion from the final grade. A flat band across the bottom of the pier
study and the small ridge visibility losses are present on both builds.

## Final checks and interpretation

44 headless entries passed, including the two-region atmosphere test,
both graphics modes and old-save restoration. The sampled Metal drive
reached the pier and stopped. See [integrated results](../records/runs/engines/photoreal-light/integration.log).
The second shoreline run passed all existing colour and motion thresholds
against the native frames. Neither this nor still captures establish smooth
performance. The separate ridge visibility check is still open.

For the low-sun study, run godot/tests/sun_occlusion.gd with --capture-trial
and an existing output directory after the Godot argument separator.
Run python3 godot/tests/sun_occlusion.py with the packaged views and
the control directory. It switches only the sun shadow map on, off and on.
The bench's shaded patch darkened by 67.1 display levels versus 13.0 in
the adjacent patch. Forecourt values were 22.5 and 4.5. Both frames
repeated exactly in the measured regions. A deliberately identical
on/off pair failed. This isolates actual shadowing while preserving the
old low-sun contrast failure for further evaluation.

The post-handoff check against [Hillaire's Earth setup](https://github.com/sebh/UnrealEngineSkyAtmosphere/blob/183ead5bdacc701b3b626347a680a2f3cd3d4fbd/Application/SkyAtmosphereCommon.cpp#L17-L47)
confirmed the Rayleigh and ozone RGB coefficients, planet radius and
Rayleigh and Mie scale heights. These are Earth model defaults, not
local atmospheric observations. No external implementation was imported.

## Packaged coast review

The first export run produced a black 14.4 h coast frame despite 1,089
draw calls. [Initial measurements](../records/runs/engines/photoreal-light/initial-failed.json)
are retained. Three new processes running the same signed app returned
45 valid images. The first repeat supplied the corrected coast frame.
The remaining comparison images are unchanged. The same native project
then drew the interior to coast transition at 14.3, 14.4 and 14.5 hours,
with glow enabled and disabled. All 120 sampled coast draws were nonblank.
[Recheck log](../records/runs/engines/photoreal-light/coast-recheck.log).

The original event remains unexplained. This corrects the evidence and
adds a detection check, without claiming a renderer fix. Run
`python3 godot/tests/verify_views.py "$PROJECT/data/views.json" "$SHOTS"`
after every capture. It rejects the failed run using both PNG data and
recorded metrics. Run coast_exposure.gd with --capture-trial in the
generated project to repeat the six lighting sequences.
