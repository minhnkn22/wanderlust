# Environment art, first pass (M3): run evidence

Recorded 2026-12-21 on an Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal,
1280 by 720. Method, findings and limits are in
[docs/godot-environment-art.md](../../../../docs/godot-environment-art.md).

"M2" is the retained M2 build (`Atmosphere-8ac3f69/MalibuOne`, cloned,
unmodified). "M3" is the same clone with this branch's scripts, shaders and
addon staged over it; data and assets are identical. Every run used an
isolated `HOME`.

| File | What it is |
| --- | --- |
| `poses.json` | The ten fixed views and two passes, as road coordinates at a station, with hour and weather. Input to `godot/tests/environment_views.gd`. |
| `midday.jpg` | Six views at 13:00, M2 left and M3 right: verge, agave bed, hillside, sidewalk wall, driver's view, beach. |
| `hours.jpg` | Verge at 17:12, hillside at 09:00, wall at 08:00, verge in rain. M2 left, M3 right. |
| `walk-pass.jpg` | Six of eleven frames along 25 m of verge on foot, M3. |
| `drive-pass.jpg` | Six of eleven frames along 300 m of road, M3. |
| `economy.jpg` | Verge, hillside and wall with `--economy`, M2 left and M3 right. |
| `report-m2.json`, `report-m3.json` | The harness's report per view: draw calls, primitives, shadow calls, luminance low, high and mean, frames the field took to settle, sky table sample, frame time, and for M3 the adapter's counts. |
| `report-m2-economy.json`, `report-m3-economy.json` | The same with `--economy`, three views and the walking pass. |
| `difference.txt` | Per view, the share of pixels whose largest channel difference between M2 and M3 exceeds 4, 12 and 30 levels of 255, and the mean difference. |
| `addon-lab.jpg`, `addon-lab.log` | `godot/tests/anka_environment_views.gd`: the addon alone in two synthetic places (a level plain and a sloped terrace 300 m away at a different height), with the sky and sun shares it checked. |

The sheets are JPEG contact sheets assembled from the harness's PNG frames,
which were deleted afterwards to save disk. They are for looking at. Numbers
quoted in the document come from the PNG frames and the reports, not from the
sheets.

Read the timings as a comparison only. The machine was running other heavy
jobs and its screen was locked, so frames were forced and never presented;
`frame_ms` is not a frame rate.

Reference photographs used for the audit are not stored here or anywhere in
Git. Their sources and licences are listed in the document.
