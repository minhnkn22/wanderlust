# Native Malibu terrain · 20 December 2026

The [driver reference](../records/runs/malibu/roadside/after/15444-14-normal-driver.webp)
shows broken stone behind the station. The native music repeat at the same
pose showed long yellow streaks and a pale verge. In a 135 × 49 px rock
patch at (945, 247) on the 1280 × 720 frames, the mean 8-bit RGB was
(192, 178, 154) in the browser and (209, 196, 152) in the native baseline.
The old material stretched one overhead projection up the cliff and mixed
sand into low ground on both sides of the road. In the [Carbon view](../records/runs/malibu-shore/after/carbon.webp)
the wet band and sand were already close. Keep those as a regression check.

## What changed

The [adapter](../godot/terrain.mjs) uses the [Pacific generator](../godot/pacific.mjs)
to splice the inland parts of [terrainRelief](../src/terrainRelief.js) and
[environment](../src/environment.js) into the [ground shader](../godot/malibu/ground.gdshader).
This keeps the browser's three rock projections, folded layers and fractures,
scrub pockets, verge noise, curvature and bounded normal gradient. The dry
gradient fades out with the existing beach mask. The strand, backwash,
reflection and foam injections still run on the beach. Dry ground has no
specular lobe. The partial beach transition blends in the coastal rock lobe.

One shared material uses the existing world normals, metre positions and
signed road distance in UV.x. Integer cycles per 512 m preserve the browser
phase across different origins. The shader reverses V on the two unflipped
repeating scans. Keep the row settings in [scenery](../godot/malibu/scenery.gd)
unchanged. [Aerial Rocks 02, Rocky Terrain 02 and Grass Path 3](../DATA.md)
are the same CC0 WebPs as the browser, verified against the native fixture.
No new textures, uniforms, models, dependencies or exporter changes.

The GLBs omit cover classes, aerial imagery coordinates and valley occlusion.
The adapter takes the neutral cover path and uses the local survey tint.
Grass Path 3 approximates the missing gravel-road dust with a scale and
linear tint matched to the mean scan colours. Cloud amount stands in for
ground rain. A hand-set dry gain drops from 1 at low sun to 0.53 in daylight
for native ACES and fill. Confirm this estimate after lighting assembly.

## Component checks

Run from the repository root with Node 24 and GODOT set to the Godot 4.7.2
executable. The first test creates a disposable project and invokes the
headless shader parser. It also checks generation twice and compares the
translated projections, rock and scrub blend, and gradient with browser GLSL.

```sh
node godot/tests/terrain.mjs
node shoreline.test.mjs
node lab/ocean.test.mjs
node lab/terrain.test.mjs
```

All four passed. The [CPU test](../godot/tests/terrain.gd) uses rounded
positions and normals from the music fixture and bilinear mip-zero sampling
of the real scans. It compares a camera-relative grid and flipped browser
images with the native fixed origin and native row orientation.

| Sample and source GLB | Crust | Brush shade | Rock band | Vector error |
| --- | ---: | ---: | ---: | ---: |
| Station cut, -89_-20 | 0.191714 | 0.102926 | 0.961578 | 0 |
| Pier hillside, -102_-19 | 0.060821 | 0.592618 | 0 | 0 |
| Carbon shelf, -88_-19 | 0.367805 | 0.917706 | 0 | 0 |

These are intermediate material values before the beach mask and lighting.
The compiled shader grew from 8,804 to 15,870 bytes. The dry branch uses
12 texture lookups per fragment, previously three. Fully masked sand skips
the inland branch. PAC1 (3,965,115 bytes) and all four copied terrain scans
matched the read-only music fixture byte for byte. Ocean-only generation
also produced the same PAC1.

For assembly, run `node godot/pacific.mjs "$PROJECT/data" "$PROJECT"` on a
writable generated project. The normal project generator already does this.
Use the generated shader, never the raw template. Compare the driver and
walk views in [the gallery](../godot/gallery.mjs), repeat the [two-phase
shore check](godot-shore.md), and measure Metal timing and distant shimmer.
GPU appearance, derivative filtering, performance and packaging await assembly.
