# M3 environment study

Fable leads the visual implementation. Evaluate light, vegetation and
surface detail from the player's viewpoint. The M2 build is a control,
not a visual target. Use registered local observations and explicitly
label proxies and artistic choices per [reality sources](reality-sources.md).
Never store the owner's desktop captures in either repository.

## Six sequences

[Region data](../godot/regions/malibu_study.json) supplies the camera
and control inputs. Coordinates are in game metres, angles in radians,
time in decimal game hours. The default sequence set is:

| View | Look for |
| --- | --- |
| Pacific, driver looking left | Haze and horizon through the window, exposure inside the cabin |
| Carbon walk | Sand scale, contact, repeated detail, water transition, footsteps |
| Hills from the pavement | Plant grounding, foliage edges, relief, depth and shimmer |
| Café at 15:45 | Shade beneath the canopy, reflected light and contact at the facade |
| Pier bench at 17:45 | Skin in shade, long shadows, water and cloud edges |
| Night rain drive | Road visibility, headlights, wet specular, wiper continuity |

Each 2.5-second replay uses the native controller at 60 Hz and draws at
every second step. The study records frames at ticks 0, 60 and 150.
Traffic is suppressed to remove moving occluders. These are controlled
samples, not a real-time performance test or a connected trip. The café
uses a fixed camera. The beach uses the existing walking avatar.

## Reproduce

Use absolute paths, a new output directory for each run and one GPU job
at a time. The driver sets a disposable HOME and requires capture mode.
No browser or live profile is used. Run from the game repository.

```sh
godot/tests/world_study.sh "$PREVIOUS" "$OUT/paths" verify
godot/tests/world_study.sh "$PREVIOUS" "$OUT/before" cinematic
godot/tests/world_study.sh "$PROJECT" "$OUT/after" cinematic
"$GODOT" --headless --no-header --path ../anka-world --script tests/compare.gd -- "$OUT/before/metrics.json" "$OUT/after/metrics.json"
```

Repeat with balanced (the game's economy mode) or reference (2× 3D scale
and 4× MSAA requested on the lab viewport). Cinematic uses current game
defaults. These are study configurations, not new player-facing settings
or an offline path tracer. Keep comparisons within a tier. Values from
Atum World's frame lab are diagnostics. Review poses visually before
accepting any change. Continue the separate 15-view package check.

## First verification

[Headless control](../records/runs/engines/environment-study/controller.log)
on Godot 4.7.2 with the retained M2 data. Two identical runs and a reversed
manifest agreed on all 18 camera records. Removing the storm throttle
failed the minimum travel guard. The engine comparator rejected both the
historic blank image and deliberately changed pose, hour, weather and
tier. Metal framing and performance await the visual implementation.

## Regression runner

The headless suite now runs the six-location manifest through the same
isolated staging path as the movement tests. It requires all 18 samples
and a successful process exit. The focused runner produced identical
camera records to the standalone trial. This catches a missing location,
an interrupted run or a blocked walk or drive before any Metal comparisons.
The addon staging in the main and terrain runners already copies the
complete engine subtree. Register the landscape adapter and addon test
when the M3 implementation is available.

## Verify the saved frames

The rendered study runs the same Pillow-based check as the signed app
captures. It also requires the three frames per location, checks their
hour, rain and tier, and rejects identical consecutive frames within a
sequence. The six current poses all move. Static controls with no motion
belong in the standard still set.

The check recomputes the engine lab's 4-pixel-stride mean display luma
from the full-size PNG. The tolerance is 0.01 display levels for float
rounding. This catches mismatched frames even when the metrics file is
valid. A matching mean is not proof of spatial alignment. Use the engine
comparison tool for pose registration and inspect the actual images.

The original black M2 coast capture failed the pixel gate. Three retained
M2 repeat folders passed, 45 images in all. A deliberately assembled
18-entry fixture from those renders passed the sequence check and then
failed on swapped pixels, duplicate frames with matching measurements,
wrong rain and a missing record. These are verifier tests only. The M3
rendering pass remains with the visual lead.

## Offscreen Metal capture

The developer machine sometimes has no drawable while locked. The window
can return an entirely black frame despite nonzero draw counts. This is
a plausible explanation for earlier failures, not a confirmed retrospective
diagnosis. For dedicated captures on a Mac use an independent render target
and the per-process Cocoa argument below. Do not change system defaults.
The application still needs a graphics device. Never accept headless
configuration checks as pixel evidence.

```sh
mkdir "$OUT/standard"
"$APP" --audio-driver Dummy -- --capture "$OUT/standard" --offscreen -NSAppSleepDisabled YES
python3 godot/tests/verify_views.py "$PROJECT/data/views.json" "$OUT/standard" --require-landscape
OFFSCREEN=1 godot/tests/world_study.sh "$PROJECT" "$OUT/hero" cinematic
```

Use a clean application profile. For a pre-M3 comparison, copy only
addons/anka_world/lab/capture.gd into an isolated clone of the old
generated project for the study runner. The old packaged executable
does not implement the new flag. Normal player launch and default
capture are unchanged. Forced draws cannot establish real-time pacing.

Standalone setup and an isolated headless probe of the game passed with
the game camera attached to the new viewport and five manual draw calls.
The probe returned before pixel readback. The 18 headless pose samples
still pass. Window and forced Metal draws must be compared after handoff.

## Integrated field check

Use the hillside viewpoint at station 15530. At 16872 a fence obscured
the near hillside. Both cinematic builds repeated the new pose. The
[recorded metrics](../records/runs/engines/environment-study/change.json)
combine the five unchanged sequences with that rerun. All 18 camera
records matched in Atum World, and both runs passed the PNG checks.
The old/new WebP pairs are tick 60. Balanced also passed all 18 M3
samples. Reference was tested on just the three hillside samples.

The [integration log](../records/runs/engines/environment-study/verification.log)
includes the 48-entry suite, the signed Mac app and the rendered parking
replay. The vehicle stops at the signpost. The shadow field is allowed
to settle before a fixed capture. The subsequent movement uses normal
updates. This study does not measure presented frame rate. Fable's
midday survey in [the art study](godot-environment-art.md) includes
closer vegetation and more extreme light angles.
