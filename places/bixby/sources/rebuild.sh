#!/bin/sh
# Everything in game/data out of the sources, from this folder:
#   sh sources/rebuild.sh onward 2                the plans of the first stretches of the road south, out of sources/road
#   sh sources/rebuild.sh little_sur [step ...]   one stretch, all its steps in about five minutes. `map` asks the map's server and is done once
#   sh sources/rebuild.sh shared [step ...]       the plants, the hills beyond and the scans that all stretches share
# Needs python3 with numpy, scipy, shapely, Pillow and rasterio, and `npm ci` in atum/tools/streets.
set -e
cd "$(dirname "$0")/.."
case "${ATUM:-atum}" in /*) export PYTHONPATH="$ATUM" ;; *) export PYTHONPATH="$PWD/${ATUM:-atum}" ;; esac
tool() { python3 -m "tools.$@"; }
which=${1:?which stretch}
shift
if [ "$which" = onward ]; then
	tool landscape.onward sources/road/onward.json sources/stretches "$@"
	mv sources/stretches.json game/data/road.json
	exit
fi
if [ "$which" = shared ]; then
	mkdir -p build
	for step in ${*:-plants far scans}; do
		echo "-- $step"
		case $step in
			# The leaves are scans of ambientCG, CC0: LeafSet013, LeafSet019 and LeafSet024 as 1K PNG from https://ambientcg.com, each unpacked in a folder of its own.
			plants) tool planting.grow sources/plants.json "${LEAVES:-build/leaves}" game/assets/plants/big_sur ;;
			far) tool measuring.ground sources/far_ground.json build/far_ground.npz
				tool measuring.aerial sources/far_photo.json build/far.png
				tool landscape.far sources/far.json game/data/far ;;
			scans) tool polyhaven restore game/assets/scans ;;
		esac
	done
	exit
fi
from=sources/stretches/$which
work=build/$which
to=game/data/stretches/$which
mkdir -p "$work" "$to"
for step in ${*:-heights above photo roads crossings streets colour bridges growth shore beside}; do
	echo "-- $step"
	case $step in
		map) tool streets.fetch $from/map $(python3 -c "import json,sys; print(*next(s['box'] for s in json.load(open('game/data/road.json')) if s['id'] == sys.argv[1]))" "$which") ;;
		heights) tool measuring.ground $from/ground.json $from/map/heights.npz ;;
		photo) tool measuring.aerial $from/aerial.json $work/aerial.png &
			tool measuring.aerial $from/aerial_fine.json $work/aerial_fine.png
			wait $! ;;
		above) [ -f $from/growth.json ] || continue
			tool measuring.ground $from/growth.json $work/growth.npz ;;
		roads) tool streets.straighten $from/roads.json $from/map/changes.json ;;
		crossings) [ -f $from/crossings.json ] || continue
			tool streets.crossings $from/crossings.json $from ;;
		streets) tool streets.build $from/map $to/town $from/map/rules.json $from/map/changes.json ;;
		colour) tool landscape.colour $from/colour.json $to/ground.webp ;;
		# Those that somebody measured, and those that the national inventory knows: NAME_bridge.json.
		bridges) for plan in $from/*_bridge.json; do
				[ -f "$plan" ] || continue
				name=$(basename "$plan" _bridge.json)
				mkdir -p $to/bridges
				tool streets.bridge "$plan" $from/map $to/town $to/bridges/$name
			done ;;
		growth) [ -f $from/growth.json ] || continue
			tool landscape.growth $from/growing.json $to/growth ;;
		shore) [ -f $from/shore.json ] || continue
			tool landscape.shore $from/shore.json $to/shore.json ;;
		# What a photograph shows beside the road.
		beside) for what in parked people; do
				[ -f $from/$what.json ] || continue
				tool measuring.along $from/$what.json $to/$what.json
			done ;;
	esac
done
