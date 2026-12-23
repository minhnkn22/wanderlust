#!/bin/sh
# build.sh WORK [mesh]: the car from its measurements, in the outside folder WORK.
# Needs PYTHON with tools/vehicles' packages plus opencv, and Blender, both described in
# the engine's tools/vehicles/README.md. "mesh" stops before the traced light.
set -e
here=$(cd "$(dirname "$0")" && pwd)
export WANDERLUST=$(cd "$here/../../.." && pwd)
export ATUM_WORLD=${ATUM_WORLD:-$WANDERLUST/../anka-world}
[ -d "$ATUM_WORLD/tools/vehicles" ] || { echo "Set ATUM_WORLD to a checkout of the engine" >&2; exit 1; }
[ -n "$1" ] || { sed -n 2,5p "$0"; exit 1; }
mkdir -p "$1" && cd "$1"
cp "$here"/*.py "$here"/measured/* .
run() { echo "== $*"; ${PYTHON:-python3} "$@"; }
run mirror.py          # the door mirror, carved from its outlines
run details.py         # the body: p2.npz
run cabin.py           # dash, doors, wheel, headliner: cab.npz
run tub.py             # floor, rear and boot
run seats.py           # seats and bench
[ "$2" = mesh ] && exit
run export.py p2.npz juniper.glb
run cabexport.py       # writes juniper-cabin.glb and juniper.json into the game
cp juniper.glb "$WANDERLUST/godot/vehicles/juniper.glb"
