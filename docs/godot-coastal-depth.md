# Malibu One coastal depth · 20 December 2026

Local isolated trial on 63eaba1 using the generated 8fe2a3a scene. The [pier](../records/runs/engines/visual-parity/coastal-depth/pier.webp) and [Carbon Beach](../records/runs/engines/visual-parity/coastal-depth/carbon.webp) include the existing buildings, boats and rocks. The separate rock material work is outside this comparison.

## What was missing

[Three.js](../src/coast.js) places two rings of terrain around the player and [weather.js](../src/weather.js) keeps only the outermost skyline band in full detail. The [scenery export](../godot/bake.js) selects road, contact tiles and sectors, omitting the rings. Native sky used all four angular silhouettes, with no relief lighting or parallax. Darkening everything would also change a nearby slope already within four luma levels of its target.

The [offline adapter](../godot/coastalDepth.mjs) uses the [range atlas](../lab/ranges.md), [road survey](../src/roadSurvey.js) and [browser range shader](../src/rangeScene.js). One static ArrayMesh covers the bounded survey, east X, south Z, up Y, in metres. The shader follows the eye for the close overlap, blends local heights out from 662 to 942 m and draws to 5.35 km. One 64 m grid replaces the browser's 32 m inner and 64 m outer spacing. Normals use central differences. No shadow casting, contacts or changes to camera far planes. The vertex shader adapts the browser's distant depth compression to Forward+ reverse Z, scaling the reserved depth interval down for short mirror frusta.

[Pacific](../godot/malibu/pacific.gd) feeds the existing sun, ridge shadow and weather state to the browser shading equations. Separate native ACES adjustments on distant land and low sky approximate [film.js](../src/film.js) aerial perspective and night response. These coefficients are artistic. The sky retains all four bands for ambient and reflection probes. The water shader, lighting of nearby objects, precipitation and global exposure are unchanged. No new textures, external packages or downloads. The existing [Mapzen, USGS and OpenStreetMap notices](../DATA.md#pacific-ranges-and-roadside-detail) are included in the generated notices.

## Integration and checks

From the repository root with a disposable generated project in P and a unique custom user directory, copy the current pacific.gd and regenerate the data. The normal fixture build already invokes this compiler.

```sh
cp godot/malibu/pacific.gd "$P/"
node godot/pacific.mjs "$P/data" "$P"
node godot/tests/coastal_depth.mjs "$P/data/pacific.bin"
node lab/rangeGrid.mjs
node shoreline.test.mjs
node lab/ocean.test.mjs
"$GODOT" --path "$P" --audio-driver Dummy --headless --script "$PWD/godot/tests/visual_light.gd" -- --capture-trial
```

These checks passed. The [pack test](../godot/tests/coastal_depth.mjs) compared 17,441 coincident vertices at station 15444 and 16,966 at 17698, including local shore heights within the blend. It also checked finite heights, unit normals, indices, submerged cells, original tide and skyline bytes and the browser fragment equations. PAC1 gains an optional shader chunk followed by positions, normals, UVs with local height in U, and indices. Each array has a little-endian raw byte count followed by a length-prefixed zlib chunk. Old packs retain the four-band fallback. Two bakes matched at 4,424,968 bytes, up 459,853. The ground shader matched the fixture byte for byte.

## Serial Metal captures

Godot 4.7.2 Forward+ on Apple M2, 1280 × 720, Dummy audio. Follow [the capture procedure](godot-visual-parity.md), using --cabin --baseline records/runs/engines/visual-parity/night. The [report](../records/runs/engines/visual-parity/coastal-depth/report.json) covers all 15 nonblank views with matching camera positions and FOV. The [capture metrics](../records/runs/engines/visual-parity/coastal-depth/metrics.json) add one draw and 56,396 primitives in each view. Only the two coastal WebPs are retained here.

| Pillow L mean, box at 1280 × 720 | Three.js | 8fe2a3a | Trial |
| --- | ---: | ---: | ---: |
| Pier headland (760,98)–(898,129) | 121.74 | 163.53 | 120.40 |
| Pier nearby slope (215,18)–(427,68) | 97.52 | 101.33 | 98.90 |
| Pier sky (1110,56)–(1260,125) | 167.50 | 182.95 | 168.42 |
| Carbon slope (825,105)–(934,125) | 112.92 | 162.29 | 110.26 |
| Carbon mixed headland (869,167)–(946,199) | 153.33 | 150.38 | 150.41 |

Broad RGB error fell from 9.59 to 7.15 at the pier, 11.85 to 8.41 at Carbon and 14.07 to 13.56 and 17.80 to 16.20 in the day and night driver frames. Cabin trim and hand patch means moved by at most 0.14. Pier water stayed at 73.32. Both [2.6 s shore comparisons](../records/runs/engines/visual-parity/coastal-depth/shore.json) passed, with motion 34.61 against 31.95 at the pier and 27.20 against 24.14 at Carbon.

[Fixed-pose p95](../records/runs/engines/visual-parity/coastal-depth/visual_timing.log) was 15.75, 12.24, 13.48 and 8.91 ms for day driver, night driver, pier and Carbon. The [previous run](../records/runs/engines/visual-parity/night/visual_timing.log) measured 15.86, 12.18, 13.86 and 8.62 ms. Each pose has 240 timed post-draw intervals. One run cannot resolve small timing changes or driving stalls.

The native ridges remain sharper and more angular. Nearby buildings obscure some vegetation visible in the browser. The rain frame retains the storm bank with a faint hill behind the road. Continuous turns, independent mirror depth checks, combined materials, packaging and full regression remain for assembly.

## Coordinator rerun

Regenerated PAC1 on a private clone of the 8fe2a3a project. The survey comparison passed at both stations and is now part of godot/check.mjs. Rebuild the Pacific data before running that suite on an older project. The runtime still accepted the previous pack in a separate headless lighting test. The ground shader was byte-identical. Range grid, shoreline and ocean checks passed.

The [15-view rerun](../records/runs/engines/visual-parity/coastal-depth/depth-rerun.json) reproduced 7.15 and 8.41 broad RGB errors at the pier and Carbon. The [second surf replay](../records/runs/engines/visual-parity/coastal-depth/shore-rerun.json) retained both motion values and returning-edge errors. These results cover the ridges alone, before shoreline material integration.

## Combined coastal package · 1306c08

The signed app's [archive](../records/runs/engines/visual-parity/coast/SHA256.txt) is 244,282,489 bytes, 1,529,916 fewer than 8fe2a3a. This comparison used the verified cache adapter plus a fresh Pacific bake. Full uncached browser extraction was not repeated. The app launched on Metal, generated 15 nonblank frames and passed strict ad hoc signature verification. The [native regression suite](../records/runs/engines/visual-parity/coast/checks.log) includes the survey, normal map, shadow and material tests. The [shore replay](../records/runs/engines/visual-parity/coast/shore.json) passed both 120-frame samples on the matching generated project. The [sampled drive](../records/runs/engines/visual-parity/coast/render.log) covered 2,260 m and parked at the pier.

The [fixed-view measurements](../records/runs/engines/visual-parity/coast/report.json) compare the [new rock material](godot-coastal-rock.md#metal-comparison-with-the-surveyed-ridges) and ridges together with the previous package and the browser. Distant pier luma dropped to 120.40 against 121.74 in Three.js. The distant slope contrast is 22.12 against 13.60, leaving a sharper silhouette. The cabin gained a more accurate horizon while café error held at 9.62 and 17.56.

| View | Previous RGB error | Combined RGB error | Previous p95 ms | Combined p95 ms |
| --- | ---: | ---: | ---: | ---: |
| [Carbon Beach](../records/runs/engines/visual-parity/coast/carbon.webp) | 11.85 | 6.70 | 9.17 | 9.16 |
| [Pier at dusk](../records/runs/engines/visual-parity/coast/pier.webp) | 9.59 | 7.08 | 14.55 | 14.43 |
| Driver, day | 14.07 | 13.57 | 15.86 | 15.98 |
| Driver, night | 17.80 | 16.20 | 12.74 | 13.02 |

[Baseline](../records/runs/engines/visual-parity/coastal-depth/baseline.log) and [combined](../records/runs/engines/visual-parity/coast/visual_timing.log) timing used 240 post-draw intervals after 45 warm-up frames in each fixed pose. The night frame maximum was 115 ms. Small differences between single runs do not establish equal frame pacing.

[Previous](../records/runs/engines/visual-parity/coast/baseline-drive.log) and [combined](../records/runs/engines/visual-parity/coast/drive.log) dry runs on isolated projects both parked within a metre of Malibu Pier. The combined run took 74.67 seconds with 21.71 ms p95 and two intervals above 100 ms, worst 210.43 ms. The previous build took 74.62 seconds with 24.47 ms p95 and no intervals above 100 ms, worst 98.97 ms. The previous run warned about 12 live objects on shutdown. These single runs do not establish sustained performance or the cause of pauses.

Opus cleared 1306c08 with nonblocking concerns. Compression can bring distant terrain ahead of buildings in mirrors beyond 487.5 m. The surveyed hills can also obscure distant parts of the simplified flat road from about 470 m. Fixed coast and rain views show a clear foreground, but the drive checks arrival rather than visual continuity of every distant object. Further checks are needed while turning. Browser release files and saves are unchanged. No hosted workflow runs for this project.

## Ridge visibility follow-up

The static survey initially serialized vertices for submerged cells even when no triangle referenced them. The updated compiler calculates normals on the original field, then compacts in survey order. The [survey tests](../records/runs/engines/visual-parity/ridge-visibility/compact.log) retain all 56,396 triangles with 28,617 instead of 53,108 vertices. Uncompressed attribute arrays shrink by 783,712 bytes. This is a payload measurement only. It does not establish lower frame times or reduced swapping.

The second UV channel component now carries signed distance in metres to the nearest segment of the 100 m path survey, positive inland and saturated at 128 m either way. U still carries local ground height. This is a coarse visual input, never a substitute for the driving or collision model. The test checks both sides of the 15,400 and 17,600 m segments independently of the nearest-point implementation. The signed distance is provisional until tested with the visibility shader, especially across bends and near the ends of the survey.

Before changing the shader, a decoded comparison with the previous bake matched all 169,188 indexed positions, normals and local heights in triangle order. The reduced pack including road distance took 4,378,573 bytes versus 4,424,968 previously on Node 24. Two bakes matched byte for byte. The headless Pacific light cycle also passed. Regenerate Pacific data for the new tests.
