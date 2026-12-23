# Malibu One · reverse mirror tilt

In the native driver's seat, select reverse with **X** at rest or back up with **S**. The two door mirrors ease down toward the curb. They stay down while R is selected, even when stopped. **W** brakes and then selects drive as the car changes direction. **I** toggles the tilt while driving. The pause card shows its current setting. The center mirror keeps its original aim.

## Implementation

- [Mirrors](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/mirrors.gd) uses the existing [baked](../godot/bake.js) [driver optics](../src/cabinSystems.js). Both door glasses have nonzero toe in this rig. The straight center glass sits slightly off center. This convention avoids depending on node order or exact placement. A future straight door glass would need an explicit role in the export.
- Each lens keeps its original position, yaw, field of view, viewport, material and culling. A local X rotation subtracts up to 0.215 radians from door pitch. The exponential response uses the [browser](../src/mirrors.js) rate of 8 per second. [Main](../godot/malibu/main.gd) advances it once per unpaused world update. A cut or cockpit return sets the current target immediately and refreshes all three views. Normal frames still schedule one slot, skipping offscreen lenses. The exterior requests none. No new textures, assets or dependencies.
- [Game](../godot/malibu/game.gd) uses the [existing gear](godot-parking.md) and keeps the default-on [browser preference](../src/cabinControls.js) separate from v1 trips. Native I writes a boolean to the mirrors section of `user://malibu-one-mirrors.cfg`. If writing fails, the toggle applies for that session. Capture mode skips reading and writing preferences and trips. Manual angle sliders and browser preference import remain outside this change.

## Verification · 20 December 2026

[Headless checks](../records/runs/engines/mirror-dip/head.log) used Godot 4.7.2 and the generated ab80f37 data. [The focused test](../godot/tests/mirror_dip.gd) reverses the lens registration order, measures the camera rays in car space, checks entry and exit easing, toggles, pause, snapshot equality, exterior and return, steering under reverse motion and both assist directions. Moonbucks and the pier each requested 8 updates in 12 moving reverse frames, never more than one per frame. The parking checks passed 252 selector comparisons.

A separate full-scene headless rehearsal of the comparison with image reads disabled and node requests cleared manually measured −0.215 / 0 / −0.215 radians in R and zero offsets on opt-out, drive and cockpit return at both stops. A three-frame startup probe twice reported 12 audio objects at shutdown (WAV streams and playback). The baseline probe and the muted full rehearsal ended cleanly. The cause remains unconfirmed. The Metal script passed syntax checks only. Pixel quality, GPU costs and performance still need assembled Metal verification.

## Reproduce

Start in the checkout with the repository dependencies available. For the assembled build, use a fresh disposable clone of that build with a unique user directory and all assembled files. This example stages the mirror change alone.

```sh
set -eu
source /tmp/malibu-env
stage=$(mktemp -d "$ROOT/MirrorDip.XXXXXX")
project="$stage/MalibuOne"
cp -cR "$ROOT/Native-ab80f37/MalibuOne" "$project"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$stage")\"|" "$project/project.godot"
cp godot/malibu/{main,game,hud,mirrors}.gd "$project/"
node godot/tests/parking.mjs "$project/data/parking.json"
"$GODOT" --headless --path "$project" --script "$PWD/godot/tests/parking.gd" -- --capture-trial
"$GODOT" --headless --path "$project" --script "$PWD/godot/tests/mirror_dip.gd" -- --capture-trial
"$GODOT" --headless --path "$project" --script "$PWD/godot/tests/mirror_dip_views.gd" --check-only -- --capture-trial
```

Run [the Metal comparison](../godot/tests/mirror_dip_views.gd) separately on the assembled Mac project.

```sh
mkdir "$stage/views"
"$GODOT" --path "$project" --audio-driver Dummy --script "$PWD/godot/tests/mirror_dip_views.gd" -- --capture-trial "$stage/views"
```

Compare the raw left, center and right strips with the seat and passenger-side views. The shop uses dry daylight and the pier uses rain at 22:00. Check the curb and the unchanged center aim in Park, reverse, opt-out, drive and return. The JSON output records pitch offsets, whole-frame calls and primitives on fixed cuts, plus live one-shot requests during ordinary driving, reversing and exterior views. Cut costs include all three lenses. Requests alone cannot establish frame times.

## Integration

The [standard headless run](../records/runs/engines/mirror-dip/integration.log) passed with the existing ab80f37 data. The [preference regression](../godot/tests/mirror_prefs.gd) uses three isolated processes. The first disables tilt, the second captures with the default setting and toggles twice, and the third verifies that the opt-out survived before re-enabling it. All three compare trip snapshots before and after toggling.

The minimal test project requested four mirror updates per 12 moving frames at each site. Repeating the same test with just the shipped display settings added restored eight per 12 at both sites. The camera frustum controls which lenses qualify. Both configurations respected the one-request limit on normal frames. This counts requests, not rendered frames.
