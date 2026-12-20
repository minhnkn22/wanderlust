# Malibu import memory · 21 December 2026

In scenery.model(), pass the GLB bytes directly to the synchronous parser and release GLTFState once generate_scene returns. The scene owns the generated meshes. The source buffer and importer arrays previously overlapped mesh packing and surface texture work. Keep the existing material and texture caches, tile residency, distances and visibility logic.

## Headless comparison

Godot 4.7.2 ed1daf0bf, staged Light-ca4a8c9/MalibuOne data and generated shaders, baseline 546f65b. Two fresh processes per model per revision in baseline, patch, patch, baseline order gave identical repeated readings. OS.get_static_memory_peak_usage() in bytes sampled immediately after model() includes startup and setup.

| Model | Mesh instances | Baseline peak | Patched peak | Reduction |
| --- | ---: | ---: | ---: | ---: |
| r53 | 1,172 | 391,817,184 | 251,437,356 | 133.9 MiB |
| cockpit | 3,546 | 308,635,955 | 240,651,752 | 64.8 MiB |

Retained bytes above setup were identical at 191,138,656 and 81,708,504 respectively. The script itself added 524 bytes to setup and retained totals. Both revisions matched on node paths, local transforms, visibility, source material names, override classes and surface arrays. Digest prefixes were d7eb9c4fff9d6ce3 and 9b08a4107a0b04a3 respectively.

These isolated peaks cannot be added together or extrapolated to whole-game RSS, GPU use, frame stalls or steady-state savings. No rendered comparison or texture pixel check. Check the full route separately before drawing performance conclusions.

## Repeat from repository root

Use a scratch project with an independent user directory. The staged data is read only. Raw repository shaders lack generated substitutions and produced shader errors in the initial setup trial, excluded above.

```sh
source /tmp/visual-stage-env
fixture=/Users/nmmacmini/Wanderlust-native/Light-ca4a8c9/MalibuOne
p=$(mktemp -d /tmp/malibu-memory.XXXXXX)
sed "s/Wanderlust-Malibu-Native/${p##*\/}/" "$fixture/project.godot" > "$p/project.godot"
ln -s "$fixture/data" "$p/data"
cp "$fixture"/*gdshader* "$fixture/splash.png" godot/tests/import_memory.gd "$p"
for rev in 546f65b HEAD HEAD 546f65b; do
  git show "$rev:godot/malibu/scenery.gd" > "$p/scenery.gd"
  for id in r53 cockpit; do
    "$GODOT" --headless --path "$p" --script res://import_memory.gd -- "$id"
  done
done
```
