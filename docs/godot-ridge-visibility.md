# Malibu One ridge visibility · 20 December 2026

The [coastal package review](godot-coastal-depth.md#combined-coastal-package--1306c08) identified two real problems. In the [original turn test](../records/runs/engines/visual-parity/ridge-visibility/original.log), mirror depth compression alone hid 29 car and 121 wall pixels visible at ordinary camera depth. Even with compression removed, the survey covered all 61 sampled road pixels and 339 of 402 car pixels. The native road follows a level deck through terrain that rises tens of metres above it.

## What changed

The [shader](../godot/coastalDepth.mjs) still uses the browser survey, near overlap, lighting and 5,350 m cutoff. Forward+ reverse Z now keeps vertices beyond the far plane inside clip space and computes depth from reciprocal clip W per fragment. This avoids interpolating compressed vertex depths across a triangle straddling the far plane. Inverse distance orders the distant layers within the last 0.001% of each perspective frustum, about 6.5 mm at the mirror limit. Main and mirror planes remain 2,200 and 650 m.

The road correction requires the matching mesh bake. UV.y contains signed distance to the sampled route. Interpolating the absolute vertex distances separately guards against false crossings between opposite saturated values. Near the level deck, the shader moves the depth of the overlapping relief toward 1,200 m by up to 85%, preserving the order for a fixed blend weight. A 450 m sample at full weight sorts at 1,087.5 m, behind the streamed road. Scenery loads within 590 m of a section's bounds, remains to 710 m and the road sections extend roughly another 300 m. The lateral blend fades from 18 to 28 m and the height blend from 8 to 18 m above the deck. These are estimates for a 64 m grid. The guard allows half a grid cell beyond the signed offset.

This is a visual depth adjustment. The painted silhouette and survey geometry stay intact. Lowering entire vertices in a trial flattened too much of the Carbon hillside, while discarding a narrow strip left holes in both headlands. The retained method can expose other scenery behind low relief inside the blended strip. Away from the strip, closer terrain continues to occlude loaded structures. No new pass, texture, target, asset, dependency, contact surface or save change. Older packs retain their own embedded shader.

## Turn test

Use a disposable generated project with a unique custom user directory. The [test](../godot/tests/ridge_visibility.gd) needs a graphical renderer and the ordinary 1280 × 720 window. Run the same script on the old PAC1 first to reproduce its failure. Then regenerate with both the signed-distance mesh and the new shader.

```sh
node godot/pacific.mjs "$P/data" "$P"
node godot/tests/coastal_depth.mjs "$P/data/pacific.bin"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/ridge_visibility.gd" -- --capture-trial
```

The [candidate run](../records/runs/engines/visual-parity/ridge-visibility/final.log) used Godot 4.7.2 Forward+ Metal on Apple M2. At stations 15800, 16100, 16600 and 16800, the car turned from −24° to +24° in 4° increments. Each pose sampled the driver and the three existing rear targets. The test moves the existing fleet to lane positions 485–710 station metres ahead and behind, refreshes every pane and tags real road, stripe, fleet and wall geometry beyond 450 m with diagnostic colors. It uses linear tone mapping without glow. Other geometry remains in the depth test. A 40-pixel band around each horizon captures the distant tags.

Counts sum pixel observations over headings. The clipped control removes custom depth and clips normally. The off control hides only the range mesh. The script compares pixel identities at the same coordinates in each pose and rejects losses against clipped depth, road or car losses against off, absent coverage or complete loss of wall occlusion.

| View and tag | Original | Clipped | Corrected | Off |
| --- | ---: | ---: | ---: | ---: |
| Driver road | 0 | 0 | 21 | 21 |
| Driver cars | 16 | 16 | 196 | 196 |
| Driver walls | 1,391 | 1,391 | 5,879 | 6,620 |
| Mirrors road | 0 | 0 | 40 | 40 |
| Mirrors cars | 18 | 47 | 206 | 206 |
| Mirrors walls | 440 | 561 | 2,704 | 2,751 |

The corrected shader lost no clipped-control pixels. It still hid 788 wall samples relative to off. These are sampled turns at fixed stations. Thin road surfaces have little coverage at this distance, especially in the side mirrors. The test does not classify every occluded wall or prove continuity through all moving-camera paths.

## Standard views

A private clone of the 1306c08 generated project used the combined compacted mesh and shader. PAC1 measured 4,379,005 bytes with 28,617 vertices and 56,396 triangles. Both survey comparisons passed. Follow the [capture procedure](godot-visual-parity.md) with `--coast --baseline records/runs/engines/visual-parity/coast`. All 15 [captures](../records/runs/engines/visual-parity/ridge-visibility/metrics.json) retained camera positions, FOV, draw and primitive counts. The [browser comparison](../records/runs/engines/visual-parity/ridge-visibility/report.json) used retained Three.js frames. Pier RGB error moved from 7.08 to 7.06, Carbon from 6.70 to 6.72 and daylight driver from 13.57 to 13.56. Night driver and both café values held. Pier headland luma was 120.42 against 120.40 previously and 121.74 in the browser.

[Fixed-view p95](../records/runs/engines/visual-parity/ridge-visibility/visual_timing.log) was 16.50, 13.11, 13.84 and 9.43 ms for day driver, night driver, pier and Carbon. The [previous run](../records/runs/engines/visual-parity/coast/visual_timing.log) measured 15.98, 13.02, 14.43 and 9.16 ms. Fragment depth writes can affect early depth rejection. Single fixed-pose runs cannot resolve that cost or establish driving performance. Packaging and full regression belong to assembly.

## Combined Mac comparison · 15ac1fa

Opus cleared the combined runtime. The [full native suite](../records/runs/engines/visual-parity/ridge-visibility/package/checks.log) passed. The extracted Mac app passed strict signature verification, launched and rendered 15 nonblank views. Its [archive](../records/runs/engines/visual-parity/ridge-visibility/package/SHA256.txt) is 244,279,344 bytes. The [fixed gallery comparison](../records/runs/engines/visual-parity/ridge-visibility/package/report.json) against 1306c08 held draw and primitive counts in every view. RGB error moved by at most 0.02 in each of six browser comparisons.

On the generated project the [turn test](../records/runs/engines/visual-parity/ridge-visibility/package/ridge_visibility.log) reproduced all 16 site and lens totals exactly. The previous build showed 0 of 61 road and 34 of 402 car observations. The corrected pass showed all 61 and 402 respectively. Of 9,371 wall observations with relief hidden, 788 remained occluded. These are repeated pixel observations, not counts of unique vehicles. The independent CPU sweep found no ridge-blocked car sightlines at 460–600 m in 3,796 samples. At 650 m 42 of 900 were blocked, and at 700 m 145 of 880 were blocked. Those intersections occurred off the roadway and may reflect actual terrain around bends. The approximate clearance strip can also expose walls through low slopes.

Run [ridge_drive.gd](../godot/tests/ridge_drive.gd) as above, supplying a separate existing directory after --capture-trial for each version. The original and revised projects reached identical sampled stations and headings. The [before](../records/runs/engines/visual-parity/ridge-visibility/package/before/16100.webp) and [after](../records/runs/engines/visual-parity/ridge-visibility/package/after/16100.webp) frames show distant structures and road detail at 16,113 m. Inspected four ordinary driver views and sampled rear textures. This does not prove correct occlusion in every direction.

The [shore replay](../records/runs/engines/visual-parity/ridge-visibility/package/shore.json) and [sampled arrival](../records/runs/engines/visual-parity/ridge-visibility/package/render.log) passed. The [real-time dry drive](../records/runs/engines/visual-parity/ridge-visibility/package/drive.log) reached the pier in 74.89 s with p95 21.74 ms versus 21.71 previously. One frame took 540 ms versus a previous maximum of 210 ms. The [fixed daylight driver](../records/runs/engines/visual-parity/ridge-visibility/package/visual_timing.log) p95 rose from 15.98 to 16.80 ms. One run per build cannot establish a cause. Browser source, profiles and release were unchanged. No hosted workflows are configured.
