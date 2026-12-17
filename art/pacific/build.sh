#!/bin/sh
# Run from the repository root. Keep intermediate model data out of src.
set -eu
export DEST="$PWD/src/assets"
scripts="$PWD/art/pacific"
cd "$(mktemp -d)"
echo "Intermediate assets in $PWD"
cp "$scripts/"*.py "$scripts/bake.sh" .
python3 fetch.py
python3 alpha.py
sh bake.sh
montage island_tree_01.webp island_tree_02.webp jacaranda_tree.webp tree_small_02.webp wild_rooibos_bush.webp grass_medium_01.webp -background none -alpha on -tile 3x2 -geometry '756x756!+6+6' -quality 91 "$DEST/chaparral.webp"
python3 light.py
node "$scripts/pack.mjs" *-full.hdr
for f in *-full.hdr.rgb; do
  w=4096
  case "$f" in kloppenheim*) w=2048;; esac
  convert -size "${w}x$((w/2))" -depth 8 "rgb:$f" -crop "${w}x$((w/4+8))+0+0" +repage -quality 94 "$DEST/${f%-full.hdr.rgb}.webp"
done
