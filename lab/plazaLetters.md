# Pier Plaza photo spot

## Evidence

The [Pismo Beach visitor bureau's Pier Plaza page](https://experiencepismobeach.com/things-to-do/pier-plaza/) describes seven-foot letters in the section **The Iconic PISMO BEACH Letters**. We use 2.134 m from the plaza paving. The page's short metadata also mentions eight feet. An engineering drawing would resolve the discrepancy.

- The bureau's [aerial view](https://experiencepismobeach.com/wp-content/smush-webp/2026/08/DJI_0010-10.jpg.webp) shows the independent letters, pier approach and four white canopies flanking the entrance. The low edge of each membrane drops to the mast.
- The [sunset view](https://experiencepismobeach.com/wp-content/uploads/2026/08/2024_Pismo_Plaza_1660x600_282d4c20-c612-4731-b9b7-dcebb56274e2.jpeg) shows red metal returns, the curved uppercase outlines, inset lines, and rosy illuminated faces.
- The [dusk view](https://experiencepismobeach.com/wp-content/smush-webp/2026/12/pismo-beach-letters-pier-plaza-dusk-hero.jpg.webp) shows a repeating blue, violet, pink and violet sequence, light on the paving, and curved canopy ribs with tensioned corners.

All three photos are references only. No part of a photograph, third-party model or downloaded font ships in this recipe. The 13 m width, case thickness, exact contours, sail dimensions, mast curvature and light transitions are photographic estimates and artistic choices. Rear access covers and mounting hardware are inferred. Small shadows use the existing renderer. The spill is a simulated additive wash, with no light cast on people. The timing represents the game sky rather than a documented Pier Plaza program.

## Recipe and limits

`src/plazaLetters.js` uses Three.js extruded shapes, as used for the steering assembly, and Wanderlust's existing static `Batch`. The custom inserts match details that a flat sign or font would lose at an angle. Supply a title and total width in metres. The original outline set currently covers A, B, C, E, H, I, M, N, O, P, R, S, T, U and Z. Santa Cruz uses an imagined matching photo spot with five additional letters. A new character needs one new template. Unsupported text fails explicitly. Origin is the center at ground height, +Y up, −Z toward the viewer and −X toward screen right. The physical cases span local Z −0.213 to +0.220 m. The return function accepts game hours from 0 to 24.

`src/plazaShade.js` uses shared geometry for a tapered steel sweep and a smoothly shaded Three.js plane shaped over a four-corner frame. Origin at center of the 0.22 m radius base, +Y up and +Z towards the high edge. The assembly measures 6.96 m across by 4.79 m high. The fabric stays above 2.14 m. The location pack supplies transforms and the world supplies collisions.

## Reproduction

Run `node lab/plazaLetters.test.mjs`. It checks the lettering under two layouts, the front orientation, physical dimensions, apertures, daylight cycle, a rotated second shade, shared geometry, clearances and mesh budgets. A CPU projection at noon and midnight from −Z looking down +Z was used to check the letter silhouettes and rear covers. For a rendered comparison, use a 40° vertical field of view at local (0, 1.55, −13) looking at (0, 1.05, 0), then move to (9, 1.65, −10) for the dusk angle. Lighting, hardware performance and location-level composition require the integrated scene.

| Assembly | Color draws | Triangles allocated | Geometry buffers |
| --- | ---: | ---: | ---: |
| Pismo Beach | 2 day, 3 night | 5,686 | 614,088 B |
| Santa Cruz | 2 day, 3 night | 4,210 | 454,680 B |
| CABO test fixture | 2 day, 3 night | 2,738 | 295,704 B |
| Canopy | 2 per copy | 3,156 per copy | 281,388 B shared |

The two original modules total 14,617 source bytes, or 5,390 bytes together with gzip at level 9 before bundling. Zero extra remote requests, dependencies or texture files. Geometry figures exclude scene objects, uniforms, retained daylight color samples and shadow passes.
