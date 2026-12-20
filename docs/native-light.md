# Coastal light and material response

Judge surface depth, continuity in motion, changing weather and legibility from the seat. Preserve human scale and everyday interactions. Compare the previous Mac build at 4d6fdc8 and keep the browser game as a separate reference.

The existing Godot Forward+ renderer supplies indirect lighting and reflections from visible surfaces, filtered sun shadows, sky reflections and ambient occlusion. Launch with user arguments `-- --economy` to disable SSIL and SSR. The sky and prior shadow system remain active. Screen-space effects cannot recover hidden geometry and can fade at image edges.

Reuse the asphalt, brushed concrete, beach scans and canopy atlas from [the catalog](../ASSETS.md). No new packages, meshes or downloads. World-scale aggregate and film follow the same coordinates on pavement and striping. The derivative helper takes a sampled height in metres for both concrete and asphalt. Roughness, optical wetness, leaf transmission and low beam energy are art-directed estimates. The survey, sun path and regional light colours remain specific to this coast. Other regions still need appropriate climate and reference material.

Regenerate the project using the [native instructions](../godot/README.md). Run `node godot/check.mjs <project>` and the existing Metal capture, visual_timing and play probes against an isolated copy. The moving rain run needs `-- --capture-trial --rain-test`. Use `-- --capture <empty-directory>` for the 15 fixed views. Never use a normal saved trip as a test fixture.

## Low sun correction

Independent review of cc49807 found no critical defects but flagged the low sun. Removing only angular distance restored the shaded pier rail, player and defined forecourt shadows in the 15-view Metal replay. Keep the ordinary filtered cascades. The rejected trial and final frames use the same survey, light energy and poses.

## Playable comparison at ca4a8c9

Godot 4.7.2 Forward+ Metal, Apple M2, 1280 × 720. The signed Mac archive is 244,324,790 bytes. Launching its extracted app with Dummy audio and capture mode produced all 15 views with the same cameras, fields of view and draw counts as 4d6fdc8. Post effects still consume frame time. The [measurements and images](../records/runs/engines/coastal-light) include 10 pairs of captures.

Run `python3 godot/tests/low_sun.py <views>` on the original PNGs. Rail and road luma contrasts were −3.7 and 11.5 with angular shadows, then 96.5 and 59.9 after correction. This guard is specific to these framed crops. Reassess if either camera or the scene layout changes.

For a standalone comparison, run the following from the repository.

```sh
R=records/runs/engines/coastal-light
node godot/gallery.mjs "$R" /tmp/Compare.html "$R/previous" --native
```

For the silent 16-second inspection reel, run the editor with the generated project and `--script "$PWD/godot/tests/coastal_reel.gd" -- --capture-trial "$FRAMES"` where FRAMES points to a new empty directory. Encode the 480 numbered JPGs at 30 fps. The fixed steps and camera pushes make this suitable for examining motion only. Use play.gd for wall time.

## What to improve next

1. Street façades still have large uninterrupted surfaces. Develop recessed window and sill geometry and interiors with believable depth using the existing building recipes. Check the sidewalk boundary and warm patch on the wet road in the rain pose.
2. Add vegetation variation and wind with consistent motion across detail levels. The current change only models light passing through the existing canopy cards.
3. Compare skin, hair and fabric against real outdoor reference under open sky, canopy shade and instrument light. Close inspection still reveals the original rigs.
4. Test a second environment before calling the regional lighting and material interface portable. Current inputs still assume this coastline. No claim of photorealism, handheld support or sustained 60 fps.

## Frame intervals

Single serial passes on the M2, median milliseconds, fixed camera with live rendering. Sample values vary with system load. Economy disables screen-space indirect light and reflections together.

| View | 4d6fdc8 | ca4a8c9 | Economy |
| --- | ---: | ---: | ---: |
| Day cockpit | 15.87 | 18.48 | 16.53 |
| Night cockpit | 12.77 | 14.95 | 12.91 |
| Pier | 13.83 | 16.04 | 13.61 |
| Carbon Beach | 8.82 | 11.15 | 8.91 |

The 27 native runner entries passed on cc49807. After removing the angular shadow change, both lighting tests passed again on ca4a8c9. The original test fixture initially lacked a player position for a sliding door. The corrected fixture exercises both meshes through a dry, wet and drying cycle. No browser game changes or public deployment. The browser production build was excluded from this native comparison.

## Real-time rain

Two serial ca4a8c9 drives reached the pier with 72 wiper cycles each. The first had a Metal fence timeout, 54 gaps over 100 ms, 48.96 ms p95 and a 1,668 ms maximum. The repeat had no timeout but still six such gaps, 21.55 ms p95 and a 660 ms maximum. Swap use was high after the first run. Attribution remains open. See play.log and repeat.log. The separate angular-drive.log is the earlier cc49807 candidate. The preview is unsuitable as evidence of smooth driving.
