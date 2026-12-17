#!/bin/sh
# Run at game root. Optionally reuse a directory of downloaded HDRs.
set -eu
dest="${1:-$(mktemp -d)}"
mkdir -p "$dest"
for spec in \
'wasteland_clouds_puresky 4k f5076d12387720b253bb1cc9a826d10fcd1f5295041f39bfaa206475a4f8042a' \
'kloofendal_overcast_puresky 2k 312b1b04b7f10057a4f1418abc59d1166c8933cc93fc72051502edaf8d6b2fcd' \
'belfast_sunset_puresky 2k 273003109ca1cfb798ce6b96e09ac8440f763d0ef0c376bbe77492613540b4a3'
do
  set -- $spec
  f="$dest/$1-$2.hdr"
  if [ ! -s "$f" ]; then
    curl -fsSL --retry 2 -A "Coastline offline game preparation" "https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/$2/${1}_$2.hdr" -o "$f"
  fi
  echo "$3  $f" | sha256sum --check
  node art/pacific/pack.mjs "$f"
  w=2048
  if [ "$2" = 4k ]; then w=4096; fi
  convert -size "${w}x$((w/2))" -depth 8 "rgb:$f.rgb" -crop "${w}x$((w/4+8))+0+0" +repage -quality 94 "src/assets/$1.webp"
done
