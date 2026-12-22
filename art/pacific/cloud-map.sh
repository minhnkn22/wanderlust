#!/bin/sh
# Rebuild the native cloud map from the CC0 original. Run at the game root.
# The sky shader finds cloud by how little colour a pixel has. Lossy WebP
# stores colour in coarse blocks, which reads as square patches of thin
# cloud, so this map must stay lossless. Optionally pass a downloaded HDR.
set -eu
name=kloofendal_48d_partly_cloudy_puresky
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
f="$work/$name.hdr"
if [ -n "${1:-}" ]; then
  cp "$1" "$f"
else
  curl -fsSL --retry 2 "https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/4k/${name}_4k.hdr" -o "$f"
fi
echo "3061c00a16ecae748e84fd6c44c04804f539c118bb66325db858bad87b11bf88  $f" | shasum -a 256 -c -
node art/pacific/pack.mjs "$f"
magick -size 4096x2048 -depth 8 "rgb:$f.rgb" -crop 4096x1032+0+0 +repage \
  -define webp:lossless=true "src/assets/${name}_lossless.webp"
