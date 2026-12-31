#!/bin/sh
# Run from the repository root. Use an empty output folder outside the project.
set -eu
mkdir -p "${1:?Pass an output folder}"
dest=$(cd "$1" && pwd)
for mode in chase road brake100 brake120; do
  size=864x486
  if [ "$mode" != chase ]; then size=768x432; fi
  "${GODOT:-godot}" --rendering-method gl_compatibility --audio-driver Dummy \
    --resolution "$size" --fixed-fps 30 --disable-vsync --path . --quit-after 580 \
    --script tools/impact/living_proof.gd -- "$mode" record "$dest" >"$dest/$mode.log" 2>&1 ||
    { cat "$dest/$mode.log"; exit 1; }
  grep '^ANKA LIVING OK' "$dest/$mode.log" || { cat "$dest/$mode.log"; exit 1; }
done
python3 tools/impact/living_edit.py "$dest" "$dest/videos"
