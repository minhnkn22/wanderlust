#!/bin/sh
# Everything in game/data out of the sources, from this folder:
#   sh sources/rebuild.sh onward 2                the plans of the first stretches of the road south, out of sources/road
#   sh sources/rebuild.sh little_sur [step ...]   one stretch, all its steps in a few minutes. `map` asks the map's server and is done once
#   sh sources/rebuild.sh shared [step ...]       the plants, the hills beyond and the scans that all stretches share: `leaves` before `plants` in a fresh copy, and `crowns` measures the redwoods
# Needs python3 with numpy, scipy, shapely, mapbox_earcut, Pillow, rasterio, opencv-python for `plants`, laspy and lazrs for `crowns`, and `npm ci` in atum/tools/streets.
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
			# Scanned leaves of ambientCG and bark of Poly Haven, both CC0, for `plants`. The same bytes as in December 2026, or it stops.
			leaves) mkdir -p build/leaves
				cp sources/leaves/polyhaven.json build/leaves/
				tool polyhaven restore build/leaves
				while read -r sum name; do
					curl -fsSL -A "Atum World scan tool" -o "build/leaves/$name.zip" "https://ambientcg.com/get?file=${name}_1K-PNG.zip"
					echo "$sum  build/leaves/$name.zip" | shasum -a 256 -c
					unzip -qo "build/leaves/$name.zip" -d "build/leaves/$name"
				done < sources/leaves/ambientcg.txt ;;
			# How tall redwoods are built: 128 that stand 10 metres free, in three squares of wood beside the road. The numbers went into plants.json by hand.
			crowns) for at in "-121.80341 36.26258 -121.80091 36.26458" "-121.7678 36.23374 -121.7653 36.23574" "-121.80563 36.26979 -121.80313 36.27179"; do
					tool measuring.lidar https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_FEMA_Z4_B2_2018 "build/crowns_${at%% *}.npz" --box $at
				done
				tool measuring.crowns build/crowns_*.npz --over 30 --apart 10 ;;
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
for step in ${*:-heights above photo roads streets houses colour bridges falls growth shore hills swell beside verge}; do
	echo "-- $step"
	case $step in
		map) tool streets.fetch $from/map $(python3 -c "import json,sys; print(*next(s['box'] for s in json.load(open('game/data/road.json')) if s['id'] == sys.argv[1]))" "$which") ;;
		heights) tool measuring.ground $from/ground.json $from/map/heights.npz ;;
		photo) tool measuring.aerial $from/aerial.json $work/aerial.png &
			# Of earlier summers as well, if `summers` in onward.json asks for them.
			for plan in $from/aerial_fine*.json; do tool measuring.aerial "$plan" "$work/$(basename "$plan" .json).png"; done
			wait $! ;;
		above) [ -f $from/growth.json ] || continue
			tool measuring.ground $from/growth.json $work/growth.npz
			# Its own ground is smoothed: crags would bear trees.
			[ -f $from/tops.json ] || continue
			tool measuring.ground $from/tops.json $work/tops.npz
			tool landscape.crags $work/growth.npz $work/tops.npz $from/map ;;
		# `roads` writes the corrections anew, and with them goes where bridges leave the ground alone. So the crossings follow it at once.
		roads) tool streets.straighten $from/roads.json $from/map/changes.json
			[ ! -f $from/crossings.json ] || tool streets.crossings $from/crossings.json $from ;;
		crossings) [ -f $from/crossings.json ] || continue
			tool streets.crossings $from/crossings.json $from ;;
		streets) tool streets.build $from/map $to/town $from/map/rules.json $from/map/changes.json ;;
		# Their real roofs and walls. The points around them are fetched once.
		houses) [ -f $from/houses.json ] || continue
			tool houses.scattered $from/houses.json $to/houses ;;
		colour) tool landscape.colour $from/colour.json $to/ground.webp ;;
		# Those that somebody measured, and those that the national inventory knows: NAME_bridge.json.
		bridges) for plan in $from/*_bridge.json; do
				[ -f "$plan" ] || continue
				name=$(basename "$plan" _bridge.json)
				mkdir -p $to/bridges
				tool streets.bridge "$plan" $from/map $to/town $to/bridges/$name
			done
			# Roads under a roof that stones slide over: NAME_gallery.json. The game draws them as it does bridges.
			for plan in $from/*_gallery.json; do
				[ -f "$plan" ] || continue
				mkdir -p $to/bridges
				tool streets.gallery "$plan" $from/map $to/town $to/bridges/$(basename "$plan" .json)
			done ;;
		# Water that falls over an edge. The survey around it is fetched once. Before `growth`, which keeps plants out of it.
		falls) [ -f $from/falls.json ] || continue
			tool landscape.falls $from/falls.json $to/falls.json ;;
		growth) [ -f $from/growth.json ] || continue
			tool landscape.growth $from/growing.json $to/growth ;;
		# The hills beyond, where those of the stretches before end. The colour of its own ground is their measure.
		hills) [ -f $from/far.json ] || continue
			tool measuring.ground $from/far_ground.json $work/far_ground.npz
			tool measuring.aerial $from/far_photo.json $work/far.png
			tool landscape.far $from/far.json $to/far ;;
		shore) [ -f $from/shore.json ] || continue
			tool landscape.shore $from/shore.json $to/shore.json ;;
		# How the waves of data/place.json bend over the beds that `streets` made. Always along the whole road, or crests break off at the lines.
		swell) tool landscape.swell game/data/place.json game/data/road.json game/data/stretches ;;
		# The road's own edge by California's rules, on the ground as `streets` left it: gravel, grass, rails over a drop, delineators, rock at a cut.
		verge) tool streets.roadside $to/town/network.json $to/town $to/roadside.json sources/road/roadside.json ;;
		# What a photograph shows beside the road.
		beside) for what in parked people; do
				[ -f $from/$what.json ] || continue
				tool measuring.along $from/$what.json $to/$what.json
			done ;;
	esac
done
