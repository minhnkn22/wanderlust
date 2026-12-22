# Reality-first reconstruction · foundational engine

For new visual work, start with evidence about the subject. The reusable part is the import, coordinate conversion, material response and tests. The actual captures, era, place, coverage and calibration belong to the regional or subject pack. Keep the playable world three-dimensional so viewpoint, lighting, weather and interactions remain live.

## What ships today

[The Malibu register](../godot/regions/malibu.json) specifies one local map, eight proxy photographs and a reference-only vehicle study. The build reads reviewed local derivatives, never arbitrary online images. The [shared source reader](../godot/foundation/sources.mjs) checks usage, role, coverage, credits, rights metadata and file digest before packing. A human must verify redistribution rights first. A digest detects changing an input after review and does not determine rights.

- The local 3,241 × 941 orthophoto is the existing USGS/NAIP mosaic in [DATA.md](../DATA.md#malibu-survey-edition). Its 2 m grid agrees with the USGS elevation samples. The native scene retains its own terrain geometry, road contact and shoreline. The map modulates the inland hills. Its colour mix reuses the browser's survey, sage and granite response, fading in from 18 to 72 m inland and strengthening with viewing distance. Roads, sand and the immediate verge retain their local surfaces. This is aerial colour, not a reconstruction of individual buildings or a live view.
- The five existing CC0 sky domes and three architectural panoramas come from other locations. They provide lighting, parallax room detail and reflections. They are not documentary views of Malibu.
- The Model Y photos and manual inform the [metric vehicle fit](../lab/vehicles/README.md). Manufacturer photography stays outside the package. Separate measured dimensions from fitted ones. Retain true 3D controls, movable glass, occlusion, mirror cameras and hands. Use rights-cleared multi-view capture for a more faithful rig. A dashboard picture cannot supply those surfaces.

## Bringing in another setting

1. Trace inputs to their original publisher or capture. Record coordinates, units, scale, capture time or unknown, and whether the source is local, a proxy or reference-only. Keep private imagery out of public Git. For footage, record observed timestamps and camera assumptions. Use motion to calibrate speed, cadence, suspension travel and camera response.
2. Prepare source-specific derivatives offline. Reproject imagery to the local level coordinate system before registration. Keep the camera calibration, masks, original scale and scene date with the pack. Avoid baking photographed shadows into relightable close surfaces. Prefer original or cleared models and scans, then model gaps from measurements. Label inferences.
3. Supply the pack to the target adapter. The first survey adapter supports single-frame lossy WebP, axis-aligned grids in metres, reversed axes and unequal spacing. First and last sample coordinates map to pixel centres. Explicit gradients control minification. A 16 m edge fade avoids a repeated border. Other projections, streamed photographic tiles, camera solving and video reconstruction are future work.
4. Check registration, side-by-side scene captures and movement at walking and driving speed. Verify performance and offline loading. The 649,232-byte survey adds one texture and approximately 15.5 MiB for a full RGBA mip chain if expanded to four bytes per pixel. Economy mode and old fixtures without registration data retain the procedural material. Re-bake the project to see the change.

## Reproduction

Run from the repository root using Node 24 and a generated project as described in the [native README](../godot/README.md).

```sh
node godot/foundation/sources.test.mjs
node godot/tests/terrain.mjs
node godot/pacific.mjs "$PROJECT/data" "$PROJECT"
node godot/facade.mjs "$PROJECT"
for mode in --normal --economy; do
  "$GODOT" --headless --path "$PROJECT" --audio-driver Dummy \
    --script "$PWD/godot/foundation/registration.gd" -- "$PWD/src/assets/pch.webp" "$mode"
done
```

The registration test checks the unflipped native texture at Carbon Beach, Malibu Pier and the road corridor against independent pixel indices derived from the elevation grid. It tests source alignment, not the final shaded result or the geographic accuracy of the original mapping.

For the Metal comparison, copy [poses.json](../records/runs/engines/reality/poses.json) to an empty output folder, then run the generated project with `--audio-driver Dummy --script "$PWD/godot/foundation/survey_views.gd" -- --capture-trial "$OUT"`. The two views of each scene use the same camera, wave phase and lighting. Check that the hillside changes without colouring the opposing open water. The [headless record](../records/runs/engines/reality/registration.log) is separate from this visual check.
