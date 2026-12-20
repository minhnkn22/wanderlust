# Coastal light and material response

Judge surface depth, continuity in motion, changing weather and legibility from the seat. Preserve human scale and everyday interactions. Compare the previous Mac build at 4d6fdc8 and keep the browser game as a separate reference.

The existing Godot Forward+ renderer supplies indirect lighting and reflections from visible surfaces, filtered sun shadows, sky reflections and ambient occlusion. Launch with user arguments `-- --economy` to disable SSIL and SSR. The sky and prior shadow system remain active. Screen-space effects cannot recover hidden geometry and can fade at image edges.

Reuse the asphalt, brushed concrete, beach scans and canopy atlas from [the catalog](../ASSETS.md). No new packages, meshes or downloads. World-scale aggregate and film follow the same coordinates on pavement and striping. The derivative helper takes a sampled height in metres for both concrete and asphalt. Roughness, optical wetness, leaf transmission and low beam energy are art-directed estimates. The survey, sun path and regional light colours remain specific to this coast. Other regions still need appropriate climate and reference material.

Regenerate the project using the [native instructions](../godot/README.md). Run `node godot/check.mjs <project>` and the existing Metal capture, visual_timing and play probes against an isolated copy. The moving rain run needs `-- --capture-trial --rain-test`. Use `-- --capture <empty-directory>` for the 15 fixed views. Never use a normal saved trip as a test fixture.

## Low sun correction

Independent review of cc49807 found no critical defects but flagged the low sun. Removing only angular distance restored the shaded pier rail, player and defined forecourt shadows in the 15-view Metal replay. Keep the ordinary filtered cascades. The rejected trial and final frames use the same survey, light energy and poses.
