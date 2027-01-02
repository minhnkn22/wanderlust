# Display

Sharp pictures on dense panels with a lower-resolution 3D pass.

A Retina Mac has two pixels to a point each way. With `allow_hidpi` off, the
system stretches one pixel over four and everything looks soft: type, faces,
distant buildings. Drawing every pixel takes two to three times as long.
`panel.gd` gives the window the whole panel, draws 3D at one pixel a point as
before, and rebuilds the rest with MetalFX spatial, or FSR 1 on other Forward+ devices. The fallback is bilinear. 2D
drawing is at full resolution. Ordinary screens are left alone.

```gdscript
const Panel_ = preload("res://addons/anka_world/display/panel.gd")
# project.godot: display/window/dpi/allow_hidpi=true
Panel_.fit(get_window(), Vector2i(1280, 720)) # window size in points
```

A Mac export needs `application/high_res=true` in its preset as well. Either
setting alone leaves the app stretched, and a run from the editor hides it.

Use `canvas_items` stretch so the interface keeps its size. Godot biases
texture detail for the upscaler by itself. A viewport of your own, such as a
mirror, keeps its own settings.

On macOS, Godot 4.7 fixes the backing scale at the highest display scale
present at launch. A window dragged to an ordinary monitor still uses that
backing scale, as do mouse deltas. Restart after connecting a denser screen
if it exceeds the launch maximum. See the [display server](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/macos/display_server_macos.mm#L1508-L1534)
and [window delegate](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/macos/godot_window_delegate.mm#L222-L251).

## The simple renderer

A browser draws with Godot's Compatibility renderer. `simple.gd` makes shaders that were written for the full one look the same there, `stack.gd` fits a ground with many scans into the sixteen pictures that a browser gives a surface, and `ahead.gd` coordinates occasion-based shader preparation with `tools/play/web/ahead.js` (recording tags, proactive `soon()`/`over()`, curtain wait, and bounded sky holds without place-specific rules). `rehearsal.gd` shows one of each kind of thing for three frames, too small to see, behind a curtain: `Rehearsal.of(things, eye)`. Without it the first parked car of a street held up a page for three seconds and the first signal for most of one. All but the last do nothing in the full renderer. What cannot be mended from inside a game, `tools/play/web/renderer.js` mends in the page. Glow and ambient occlusion are best switched off there: they take the picture through a buffer that cuts off all that is brighter than white.

It has no other threads either. `bits.gd` takes what a new part of a place has to do in small pieces and does some milliseconds of it in each frame, `glb_meshes.gd` reads the files of `tools/kerbside/mesh.py` one mesh at a time, and `rehearsal.gd` shows one of each kind of thing behind a curtain. `Rehearsal.materials(parent, items, eye, options)` (and the optional `options` argument to `Rehearsal.of`) also warms lists of `Material`/`Shader` entries on an isolated `WARM_LAYER` (`1 << 18`) with optional `spot_light` / `omni_light` (omni shadows off by default for phones) so temporary warm-up lights never compile light variants on surrounding world geometry.

## Adaptive quality ladder and pixel-budget scaling

`ladder.gd` is the **one owner of runtime 3D rendering scale** — opt-in (`enabled = false`, `pixel_budget = 0.0` by default), with no second ladder.

- **Adaptive rungs (`enabled = true`)**: steps down cheapest-for-the-eye first along a configurable `ladder` (default 7 rungs including an emergency rung, or `Ladder.pixel_rungs()` for scale-only stepping), probes pixels vs geometry without judging a scale cut deferred during `is_busy`, plunges within ~1–3 s on `< 20 FPS` emergencies, detects 30 Hz display locks (`locked30`) and thermal drift, optionally persists steady state to `persist_path`, and optionally publishes `window.atumPace` / reads `window.atumPacePin` (`web_publish = true`).
- **Pixel-budget scaling (`pixel_budget > 0.0`)**: pairs `panel.gd` (`Panel.PIXEL_BUDGETS` — 1.0 M native, 2.6 M desktop web, 1.6 M touch web — `Panel.budget_for()`, `Panel.share()`, `Panel.plan_budget()`) with `ladder.bind_viewport(window, points)` so 3D resolution tracks physical canvas pixels and never drops below one 3D pixel per logical point (`1 / density`) while reacting to `size_changed` and `dpi_changed`.
- **Temporary supersampling (`ladder.refine(to)`)**: raises the scale ceiling (for example `1.6` while a cutaway plan is open on an ordinary screen, still bounded by `pixel_budget` so dense/phone canvases never overshoot their budget), snapshots adaptive walking state while refined, and restores it cleanly on `refine(1.0)`.

```gdscript
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Ladder := preload("res://addons/anka_world/display/ladder.gd")

var ladder := Ladder.new()
ladder.pixel_budget = Panel_.budget_for(OS.has_feature("web"), DisplayServer.is_touchscreen_available())
ladder.ladder = Ladder.pixel_rungs()
ladder.enabled = true
add_child(ladder)
ladder.bind_viewport(get_window(), Vector2i(1280, 720))
# When opening a sharp overhead plan:
ladder.refine(1.6)
# When returning to eye level:
ladder.refine(1.0)
```

Wire game hooks via `on_apply`, `on_scale`, `is_busy`, `is_paused` and `effective_scale`. Checked in `tests/anka_display.gd` and `tests/anka_phone_display.gd`.

## Cost

MacBook Air M2, four Malibu views, uncapped offscreen mean frame time
on a busy machine. Rebuilding 2560 x 1664 from 1280 x 832 took 1.8 to
3.5 ms more than drawing 1280 x 720. This includes the taller picture.
The earlier measurements at native resolution and with temporal upscaling
used a timer that could count extra draws. Repeat before comparing costs.

## Limits

The upscaler sharpens what is there. The first release gave it raw stair
steps and a player saw them on every white railing and as outlines on water
glitter. `fit()` now turns on SMAA, which Godot runs after the tone curve and
before the upscaler, for 0 to 0.4 ms on an M2. With 4x multisampling as well,
thin lines such as plank gaps stop breaking into dots, for 1.2 to 2.6 ms.

Compared with a reference drawn at every pixel, while driving at 55 mph:

| 3D picture | Detail, reference = 1 |
| --- | --- |
| 2x multisampling | 1.19, over-sharpened |
| 4x and SMAA | 1.07 |
| MetalFX temporal | 0.64, soft, faint ghosts of leaves |

Temporal is the calmest in a still view and hides shadow sampling patterns.
It costs 3 to 5 ms more and loses fine detail in motion.

`tests/anka_display.gd` checks the plans headless, and a real window when
there is a display.
