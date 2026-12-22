# Material transfer in Malibu One

20 December 2026 · Native comparison · Node 24 and Godot 4.7.2 headless

The paired 15,444 m daytime driver views show dark, flat vegetation on the
slope above the shop. The same cards appear in highway sections and terrain
cells. Three distinct losses are measurable before lighting.

- [Chaparral](../src/chaparral.js) and [habitat shapes](../src/habitatShape.js)
  use a rounded normal on both sides of each card. The generic two-sided
  material omitted that override. The shared canopy shader carries the
  authored normal through the vertex stage, uses Lambert diffuse and restores
  the original mip bias, alpha boost and cutout threshold. Palm fans keep
  their own normals and 0.31 threshold.
- The cached glTF has 700,469 of 1,517,770 canopy vertices above 1 in at
  least one linear RGB channel, peaking at 4.196. Godot's ArrayMesh clamps
  them to 1. Before scene generation, divide bright colours by their rounded-up
  peak. Store the reciprocal in the unused alpha byte and reconstruct RGB
  before interpolation. The atlas supplies opacity. This reuses the existing
  RGBA8 buffer with no geometry or draw additions. It requires a one-time
  import pass over the cards.
- Canvas PNG conversion zeroed transparent texels. At mip 4, mean linear
  green over the same 5,815 texels above the cutoff was 0.1031 for the original
  WebP, 0.0809 for the PNG and 0.0983 after Godot's fix_alpha_edges before
  mip generation. The repair cost 130 ms once in a local probe. New exports
  retain the original 1,922,730-byte WebP in place of the 5,413,926-byte PNG
  and identify the canopy explicitly. Legacy caches use the lit, vertex-painted
  0.245 cutout signature.

## Cockpit

The GLBs retain base tint, scalar metallic and roughness factors. The old
manifest only transferred albedo. The [baker](../godot/bake.js) now retains
the normal maps and scalar strengths from [upholstery](../src/upholstery.js)
and [fascia](../src/fascia.js), plus the green roughness channel from packed
leather and suede scans. All maps on one finish must share its UV transform.
Flip V in the exported mesh and keep the original scan rows. Godot generates a binormal along decreasing V, so this preserves the source normal direction. Godot generates
tangents only for a cockpit with normal maps. Original assets and [source
notices](../DATA.md) are unchanged. No extra dependencies.

## Checks and assembly

Run the [material check](../godot/tests/materials.gd) on a generated project
with current scripts. The optional flag requires refreshed cabin maps.

```sh
node --check godot/bake.js
"$GODOT" --headless --path "$OUT/MalibuOne" --quit-after 2 \
  --script "$PWD/godot/tests/materials.gd" -- --expect-scans
```

The legacy cache works immediately for foliage. To refresh only the cabin
in a separate cache, use an existing MALIBU_CACHE and a new OUT outside the
checkout. Rebuild the cockpit GLB, manifest and textures together.

```sh
stage=$(mktemp -d)
rsync -a --exclude='cabmap*' "$MALIBU_CACHE/" "$stage/"
dev-server run --name malibu-material-cabin -- env CABIN_ONLY=1 node godot/export.mjs "$stage"
MALIBU_CACHE="$stage" node godot/build.mjs "$OUT"
```

| Imported section | Vertices above 1 | Maximum absolute linear RGB error |
| --- | ---: | ---: |
| r53 roadside | 9,687 | 0.01567 |
| -91_-21 hillside | 13,365 | 0.01177 |

Both retained triangle indices, normals (dot above 0.999) and one shared atlas.
The original cockpit loaded with zero auxiliary maps. A Node probe used Three
materials with the original scans and stubbed browser I/O. It checked UV
repeats and byte equality. Applying its scan metadata to a temporary copy of
the cached cockpit verified 24 meshes with normals and four with roughness
maps. The isolated window test passed for both drivers. These are fixture
results. The browser extraction and Metal shader output still need verification.

Compare the driver and café walk at 14:00 and 21:00, including right-side
foliage, rim, dash, reflections and distant shimmer. Measure startup and draw
costs on the assembled build. Wind, leaf transmission, separate short-range
fade, per-instance roadside tints, upholstery mottling, sheen, AO and analytic
window lighting remain outside this transfer.

## Actual cabin refresh

The CABIN_ONLY export ran against the browser source in a disposable Chrome profile. It produced eight normal-mapped material definitions. The assembled Godot import check found 26 meshes with normals and four using packed roughness, superseding the fixture counts. [Initial assembled comparison](../records/runs/engines/visual-parity/materials/report.json) uses the previous world cache with the updated cockpit, native canopy recovery, Pacific, vehicle lighting and terrain changes. All 15 captures were nonblank. The hillside region moved from a mean of 174.82 to 143.29 against 138.42 in Three.js. The visor and night mirrors still lack detail. The first render pass showed no change in the reported draw counts.

Independent review identified inverted relief in the trial cache. The new export moves the vertical flip to mesh UVs. Regenerate cockpit.glb, cabin.json and all cabmap files together. The material test rejects intermediate flipRows metadata and checks binormal direction on well-aligned triangles. The refreshed export passed 35,172 triangle samples. The native runner now requires a refreshed cockpit cache.
