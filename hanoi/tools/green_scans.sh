#!/bin/sh
# Brings the scans and leaves again and packs them: PYTHON=... sh tools/green_scans.sh FOLDER. Then plants grow out of the leaves.
# Python needs numpy and opencv. About 300 MB and four minutes.
set -eu
cd "$(dirname "$0")/.."
: "${PYTHON:=python3}"
from=$(mkdir -p "$1" && cd "$1" && pwd)
out="$PWD/game/assets/scans"
mkdir -p "$out"
acg() { [ -d "$from/$1" ] || { curl -fsL -o "$from/$1.zip" "https://ambientcg.com/get?file=$1_$2-JPG.zip"; mkdir "$from/$1"; unzip -oq "$from/$1.zip" -d "$from/$1"; }; }
haven() { for part in diff nor_gl; do [ -f "$from/$1_$part.jpg" ] || curl -fsL -o "$from/$1_$part.jpg" "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/$1/$1_${part}_2k.jpg"; done; }
pack() { "$PYTHON" atum/tools/scan_pack.py "$1" "$2" "$out/$3.scan.bin"; }
for pair in asphalt_01:asphalt brushed_concrete:concrete dry_ground_rocks:soil; do
  haven "${pair%%:*}"; pack "$from/${pair%%:*}_diff.jpg" "$from/${pair%%:*}_nor_gl.jpg" "${pair##*:}"
done
for pair in Grass004:grass_lawn Ground037:grass_rough Ground080:sand Rocks023:stones Bark007:bark_smooth Bark012:bark_palm; do
  id=${pair%%:*}; acg "$id" 2K; pack "$from/$id/${id}_2K-JPG_Color.jpg" "$from/$id/${id}_2K-JPG_NormalGL.jpg" "${pair##*:}"
done
for id in LeafSet022 LeafSet024 Foliage006; do acg "$id" 1K; done
cd atum && "$PYTHON" -m tools.planting.grow ../game/data/green.json "$from" ../game/assets/plants
