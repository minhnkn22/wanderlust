#!/bin/sh
# Ocean Park on this computer, from hanoi/:
#   sh tools/try.sh            plays it, middle quality. `sh tools/try.sh full` and `sh tools/try.sh cheap` are the other two
#   sh tools/try.sh numbers    measures the showcase drive in middle quality, about two minutes, into numbers.txt. `numbers full` and `numbers cheap` do the others
# The first time it makes the place, which takes about ten minutes. ENGINE: a clone of Atum World, ../../atum-world unless set.
set -eu
cd "$(dirname "$0")/.."
: "${GODOT:=$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}" "${ENGINE:=$(cd .. && pwd)/../atum-world}" "${PYTHON:=python3}"
export GODOT ENGINE PYTHON
[ -x "$GODOT" ] || { echo "Godot 4.7.2 is missing: brew install --cask godot"; exit 1; }
if [ ! -f game/data/finish/finish.json ]; then
  # What the tools need, in a folder of its own.
  if ! "$PYTHON" -c 'import numpy, shapely, mapbox_earcut, PIL, rasterio, pyproj, cv2, scipy, trimesh, meshoptimizer' 2>/dev/null; then
    [ -d build/venv ] || "$PYTHON" -m venv build/venv
    build/venv/bin/pip install -q numpy shapely mapbox_earcut Pillow rasterio pyproj opencv-python-headless scipy trimesh meshoptimizer
    PYTHON=$PWD/build/venv/bin/python; export PYTHON
  fi
  command -v node >/dev/null || { echo "Node is missing: brew install node"; exit 1; }
  sh tools/all.sh
fi
[ -d game/.godot ] || "$GODOT" --headless --path game --import >/dev/null 2>&1 || :
# Pictures as the graphics card likes them: a quarter of their memory. Once, some minutes. After that only what is new.
pack() { echo "Packing the pictures for the graphics card, once, about ten minutes"; "$GODOT" --headless --path game --script "$PWD/atum/tools/play/pack.gd"; }
if [ -f atum/tools/play/packed.py ]; then "$PYTHON" atum/tools/play/packed.py game || pack
elif [ ! -d game/data/pictures ]; then pack
fi
case "${1:-middle}" in
  numbers)
    level=${2:-middle}; [ "$level" = full ] && level="" || level="--$level"
    "$GODOT" --path game --resolution 1920x1080 --script "$PWD/tools/numbers.gd" -- $level;;
  full) "$GODOT" --path game;;
  *) "$GODOT" --path game -- "--${1:-middle}";;
esac
