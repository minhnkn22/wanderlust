# Near vegetation and ground cover (M3): run evidence

Recorded 2026-12-21 on an Apple M2 Mac mini, Godot 4.7.2 Forward+ on Metal,
1280 by 720. Method, findings and limits are in
[docs/godot-vegetation.md](../../../../docs/godot-vegetation.md).

"Before" is the retained build `Living-1480c48-checked/MalibuOne`, cloned and
unmodified. "After" is the same clone with this branch's `scenery.gd`,
`flora.gd`, `landscape.gd`, `main.gd` and `addons/` staged over it. Data and
assets are identical. Every run used an isolated `HOME`, forced frames into
a viewport of its own and never presented one.

| File | What it is |
| --- | --- |
| `poses.json` | Fixed views and passes as road coordinates at a station, with hour and weather. Input to `godot/tests/environment_views.gd`. |
| `midday.jpg` | Verge, agave bed, hillside, verge from above, driver's view and sidewalk wall at 13:00. Before left, after right. |
| `second-setting.jpg` | Another part of the corridor: a hillside verge at station 16400, a house yard at 16800, a garden wall at 17600 and the hill above 16400. Before left, after right. |
| `hours.jpg` | Verge at 17:12, hillside at 09:00, verge in rain. Before left, after right. |
| `controls.jpg` | Verge, then the yard: before, cover alone (`--no-kits`), kits alone (`--no-cover`), both. |
| `contact.jpg` | The road edge from 1.5 m, before and after, then the cover mask at that view and at the garden wall: red plantable, black paving, cyan structures. |
| `economy.jpg` | Verge, hillside and yard with `--economy`. Before left, after right. |
| `walk-pass.jpg`, `drive-pass.jpg` | Six of eleven frames along 25 m of verge on foot and 300 m of road, after. |
| `report-before*.json`, `report-after*.json` | The harness's report per view: draw calls, primitives, shadow calls, luminance, frames the field took to settle, frame time, and for the after build the adapter's counts. |
| `report-no-flora.json`, `report-no-kits.json`, `report-no-cover.json` | The same for the after build with the pass, or one half of it, switched off. |
| `difference.txt` | Share of pixels that changed: before against after, before against after with `--no-flora` (none), and one view reached twice by different routes (none). |
| `addon-lab.jpg`, `addon-lab.log` | `godot/tests/anka_vegetation_views.gd`: the addon alone in two synthetic places, from above, with its masks and the numbers it checked. |

The sheets are JPEG contact sheets assembled from the harness's PNG frames,
which stay outside Git. They are for looking at. Numbers quoted in the
document come from the PNG frames and the reports.

Read the timings as a comparison between two builds in one session. Frames
were forced and never presented, so `frame_ms` is not a frame rate.

No reference photograph is stored here or anywhere in Git.
