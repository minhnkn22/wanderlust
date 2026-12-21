# A view through the glass

Native façade work, 21 December. The survey and road coordinates remain unchanged. These are plausible residential and pier interiors using existing CC0 reference panoramas, not measurements of the rooms at those addresses. They have no entrances, collisions or new playable floor area. The visitable café and the vehicle keep their own materials.

The existing glTF cache holds 330,966 vertices in ten architectural glass surfaces. Preserve Batch.quad six-vertex layout. The importer projects neighbouring vertical faces onto the first horizontal edge, groups up to four matching openings within 7.8 m, and bakes their room offsets and a stable centre seed. The grouping handles a strip of adjacent quads or intact six-face boxes. Wide breaks, different floors, perpendicular faces and narrow returns stay separate. Changes to batching or vertex welding require revalidation. Openings are inferred and can split a larger living room.

The Godot adapter consumes the original windowStudy.js ray-box intersection, furnishings, drapes, shades and glint. The actual geometry retains its old thickness. Inset and sash highlights are optical. Two room panoramas and a balcony reflection can repeat. They cannot show the actual local view or occupants. Sun direction and weather come from Pacific. Stucco replaces the generic concrete scan for the wall role. The existing five web assets add 326,486 bytes to native data. See DATA.md for credits. No new downloads or dependencies.

Build as in godot/README.md. For an older scratch copy, copy the runtime scripts and run `node godot/facade.mjs <generated-project>`. Run `node godot/check.mjs <generated-project>`. For the [paired Metal captures](../records/runs/engines/architecture), copy views.json there into data/views.json in disposable projects only and run each with `-- --capture <empty-directory>`. Twelve views cover four angles at 14:00, 17:24 and 21:00. The previous project uses ca4a8c9. The candidate added zero primitives and 0–9 calls in these views. The previous normal-map assertion rejected every material except rock. It now requires the correct plaster normals on walls and preserves the other exclusions.

See [import memory](native-import-memory.md) for separate early-release measurements. These do not establish lower steady-state memory or fewer driving stalls.

## Native preview bc8a80e

The signed 244,637,103-byte Mac ZIP launched into capture mode and rendered all 15 standard views. Low sun contrasts at the pier and road were 96.5 and 59.9. The native suite passed including grouping on rotated fixtures, old saves, both drivers, handling and traffic. The editor drove the built project in rain for 76.02 s. It reached the pier with 72 wiper cycles. One of 4,543 frames exceeded 100 ms, with a maximum of 532.14 ms and p95 of 19.81 ms. Headless tests were also finishing during this run. No reliable inference about sustained performance or improvement from one trip.

For the paired checks run `node godot/tests/facade_views.mjs <old-scratch> <new-scratch> <new-output-directory>` with GODOT set. The runner temporarily substitutes the twelve camera records and restores the originals. Never use live project directories. Each site has two camera angles. Stills show the rendered effect. The actual rooms and street-facing reflections are inferred. Repeated imagery, sparse nighttime landscaping, the transition at extreme oblique angles and distant frame stability need further work.

## Review follow-up · 21 December

Opus approved d739d38 after the full native suite and a headless probe of 55,161 glass quads. The grouping ran once during import. The 532 ms driving stall remains unattributed. The follow-up adds no runtime changes. A fresh build accepted 175 sections, and a disposable copy with a duplicated glass primitive in sector27 failed before export. The opening fixture now verifies shared front and rear spans across three adjacent six-face boxes and excludes their narrow returns.

## Frames, glass, plaster and entrances · 22 December

The [architecture detail pass](godot-architecture-detail.md) builds on these rooms: real frames in front of every pane, per-pane glass optics with a daylight balance, a plaster finish that knows each block's edges, and lit entrance fittings. The room shader keeps its night behaviour; by day it is dimmed against the reflection when the pass is on, and unchanged when it is off.
