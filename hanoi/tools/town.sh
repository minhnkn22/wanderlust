#!/bin/sh
# The town from its map, corrections and rules, in about three minutes: PYTHON=... sh tools/town.sh
# Python needs numpy, shapely, mapbox_earcut, Pillow, rasterio and pyproj.
set -eu
cd "$(dirname "$0")/.."
: "${PYTHON:=python3}"
[ -d atum/tools/streets/node_modules ] || npm ci --prefix atum/tools/streets
"$PYTHON" tools/corrections.py
cd atum
"$PYTHON" -m tools.streets.build ../sources/ocean-park ../game/data/town ../sources/ocean-park/rules.json ../sources/ocean-park/changes.json
