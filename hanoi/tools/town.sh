#!/bin/sh
# The town from its map, corrections and rules, in about three minutes: PYTHON=... sh tools/town.sh
# Python needs numpy, shapely, mapbox_earcut, Pillow, rasterio and pyproj.
set -eu
cd "$(dirname "$0")/.."
: "${PYTHON:=python3}"
[ -d atum/tools/streets/node_modules ] || npm ci --prefix atum/tools/streets
"$PYTHON" tools/corrections.py
"$PYTHON" tools/plots.py
cd atum
"$PYTHON" -m tools.streets.build ../build/ocean-park ../game/data/town ../build/ocean-park/rules.json ../build/ocean-park/changes.json
