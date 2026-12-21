# Dry sand, the tide line and deposits (M3): run evidence

Recorded 2026-12-22 on an Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal,
1280 by 720. Method, findings and limits are in
[docs/godot-beach.md](../../../../docs/godot-beach.md).

"Before" is the retained build `Vegetation-0abf186/MalibuOne`, cloned and
unmodified; its `scenery.gd` and ground shader are those of `188d5a0`.
"After" is the same clone with this branch's `scenery.gd`, `coast.gd`,
`addons/anka_world/shore/` and the recompiled `ground.gdshader` staged over
it. Data and assets are identical. Every run used an isolated `HOME`, forced
frames into a viewport of its own and never presented one, except
`living_coast.gd`, which draws the game's own window.

| File | What it is |
| --- | --- |
| `poses.json` | Thirty fixed views and five passes as road coordinates at a station, with hour and weather. Input to `godot/tests/environment_views.gd`. |
| `midday.jpg` | Carbon Beach (station 15330) and the pier beach (17860) at 10.5 h, standing and looking down. Before left, after right. |
| `tide-zone.jpg` | Both beaches toward the water and along the last tide's line. Before left, after right. |
| `low-sun.jpg` | Both at 17.3 h: from 0.3 m, across the ruts, along the line. Before left, after right. |
| `rain-and-wrack.jpg` | Rain at both, and the pier beach's line close. Before left, after right. |
| `ruts-distance-wrack.jpg` | Ruts at midday, both beaches from the road, a wrack heap close, dry sand close at 17.3 h. Before left, after right. |
| `motion.jpg` | Three passes, frames 0, 4 and 8 of 9. For each, before above and after below: Carbon at 17.3 h and the pier beach at 10.5 h, 8 m each, and Carbon's tide line, 4 m. |
| `economy.jpg` | Carbon standing, the pier beach's line and Carbon from 0.3 m at 17.3 h with `--economy`. Before left, after right. |
| `footprints.jpg` | `godot/tests/living_coast.gd`: the full game with the player's prints at Carbon and the pier. Before left, after right. |
| `diagnostic.jpg`, `coast.json` | `godot/tests/coast_views.gd`: dry sand and the damp face at stations 15339 and 17865, at 10.5 h and 17.3 h, pass off and on, and the tones, ratios and counts read from them. |
| `addon-lab.jpg`, `addon-lab.log` | `godot/tests/anka_shore_views.gd`: the addon alone in two made-up places. Per place: trodden square, trodden ground from above, ripple square, rippled ground, wrack plate, pebbles in their band (white, from above), a view along the line, scatter plate. |
| `report-before*.json`, `report-after*.json` | The harness's report per view: draw calls, primitives, shadow calls, luminance, frames to settle, frame time, and for the after build the `coast` counts. |
| `report-no-deposits.json` | The after build with `--no-deposits`. |
| `measurements.txt` | The pace table and each run behind it, steadiness of frames 5 cm apart, `--no-shore` against the unchanged build, the shore gate on both builds in one session, the footprint figures and the `coast_views.gd` log. |

The reference photographs are not here. They are listed with author and
licence in the document and were kept outside Git.
