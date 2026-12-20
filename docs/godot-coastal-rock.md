# Carbon Beach and pier rock materials

20 December 2026 · Node 24 and Godot 4.7.2 headless · [Results](../records/runs/engines/visual-parity/coastal-rock/headless.log)

The [8fe2a3a Carbon frame](../records/runs/engines/visual-parity/night/carbon.webp)
has a rock mean and standard deviation of 60.02 and 41.89 against
[46.65 and 23.93 in Three.js](../records/runs/engines/visual-parity/night/report.json).
The [pier at sunset](../records/runs/engines/visual-parity/night/pier.webp)
already has deeper shadows than the [browser](../records/runs/malibu-shore/after/pier.webp).
A uniform darkening would work against the second view.

## What reaches the camera

A Three.js Raycaster probe used [the saved poses](../godot/views.mjs), 54° vertical
FOV and 1280 × 720 pixel centres at five-pixel intervals. These are first
intersections with nearby cached static meshes. Water is drawn separately.

| Half-open box | Hits on the same scan | Road section |
| --- | ---: | --- |
| Carbon (24,277)–(138,380) | 483/483 | r53 |
| Pier (1070,219)–(1160,232) | 54/54 | r61 |

The coordinator measured mean Pillow L of 69.45 in the tighter Carbon
box against 49.67 for the resized browser reference.

Both hit the CC0 Poly Haven coast_rocks_02 scan from [headlands.js](../src/headlands.js).
The [existing preparation](../art/pack.sh) multiplies occlusion into the colour
map and retains the OpenGL normal map. See [source notices](../DATA.md).
Across seven sections, all 23 meshes match the original [packed geometry](../art/bake.py)
indices and (U, 1−V) within 4.46e−8. The instance tint is white. Decoding
the retained PNG and original diffuse WebP in Godot produced identical RGB
at every pixel. No albedo or placement correction was warranted.

The [baker](../godot/bake.js) previously exported normal maps only for cabin
materials. It now transfers both source WebPs for this scan using the
same UV checks. [Scenery](../godot/malibu/scenery.gd) keeps StandardMaterial3D
with Lambert diffuse, GGX specular, clamped edges, unit normal strength and
roughness, double-sided faces and shadow reception. The browser excludes
these rocks from shadow casting. Godot now does too. No added passes,
custom shader, exposure adjustment, new assets or dependencies.

Godot SurfaceTool generates tangents only for these meshes before ArrayMesh
compression. Regenerating after compression moved some vertices by up to
0.77 mm in a rejected trial. The retained path left positions, indices
and UVs unchanged. One isolated headless probe took 78 ms across 23 meshes
during import. Native vertex tangents approximate Three's per-fragment
derivative frame, especially under nonuniform scaling.

## Assembly

New world exports carry the metadata. An unmodified v1 cache still loads
with the old appearance. For the retained 8fe2a3a cache, run from the repo
root with MALIBU_CACHE set to the original scenery directory.

```sh
stage=$(mktemp -d)
node godot/coastal-rock.mjs "$stage/scenery"
export MALIBU_CACHE="$stage/scenery"
```

Use that cache for the normal [native assembly](../godot/README.md#rebuild)
in a new output directory. The [adapter](../godot/coastal-rock.mjs) checks
the original PNG digest and requires a new destination. If the legacy PNG
encoding differs, regenerate the world without MALIBU_CACHE. The staged
cache shrank by 1,815,262 bytes. All GLBs, other maps and unrelated material
definitions stayed unchanged. A Node fixture used the baker's material
function with Three r187 and stubbed image I/O. It reproduced the two maps
and material values, skipped a different rock scan and rejected inverted UVs.
Browser extraction has not been rerun for this change.

On a disposable generated project with an isolated profile, run

```sh
"$GODOT" --headless --path "$PROJECT" --quit-after 2 \
  --script "$PWD/godot/tests/materials.gd" -- --expect-scans --expect-rocks
```

Both sites passed with one shared material and 7,610 well-aligned triangle
samples pointing along the source V direction. Canopy, cockpit and trim
checks passed. Assembly still needs Metal comparisons of the two boxes,
the broader Carbon patch, shadowed gaps, adjoining sand and moving surf.
Check startup, frame time, memory and shadow draws. The headless results
establish the transfer only. They do not measure a change in rendered contrast.
