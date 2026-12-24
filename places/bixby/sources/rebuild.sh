#!/bin/sh
# Everything in game/data out of the sources: sh sources/rebuild.sh [step ...], from this folder. Without a step, all of them, in about five minutes.
# Needs python3 with numpy, scipy, shapely, Pillow and rasterio, and `npm ci` in atum/tools/streets.
set -e
cd "$(dirname "$0")/.."
export PYTHONPATH="$PWD/${ATUM:-atum}"
tool() { python3 -m "tools.$@"; }
mkdir -p build game/data/town game/data/bridges
for step in ${*:-heights photo roads streets colour bridges growth plants far shore parked scans}; do
	echo "-- $step"
	case $step in
		heights) tool measuring.ground sources/ground.json sources/map/heights.npz ;;
		photo) tool measuring.aerial sources/aerial.json build/aerial.png
			tool measuring.aerial sources/aerial_fine.json build/aerial_fine.png ;;
		roads) tool streets.straighten sources/roads.json sources/map/changes.json ;;
		streets) tool streets.build sources/map game/data/town sources/map/rules.json sources/map/changes.json ;;
		colour) tool landscape.colour sources/colour.json game/data/ground.webp ;;
		bridges) tool streets.bridge sources/bixby_bridge.json sources/map game/data/town game/data/bridges/bixby
			tool streets.bridge sources/rocky_bridge.json sources/map game/data/town game/data/bridges/rocky ;;
		growth) tool measuring.ground sources/growth.json build/growth.npz
			tool landscape.growth sources/growing.json game/data/growth ;;
		# The leaves are scans of ambientCG, CC0: LeafSet013, LeafSet019 and LeafSet024 as 1K PNG from https://ambientcg.com, each unpacked in a folder of its own.
		plants) tool planting.grow sources/plants.json "${LEAVES:-build/leaves}" game/assets/plants/big_sur ;;
		far) tool measuring.ground sources/far_ground.json build/far_ground.npz
			tool measuring.aerial sources/far_photo.json build/far.png
			tool landscape.far sources/far.json game/data/far ;;
		shore) tool landscape.shore sources/shore.json game/data/shore.json ;;
		parked) tool measuring.along sources/parked.json game/data/parked.json
			tool measuring.along sources/people.json game/data/people.json ;;
		scans) tool polyhaven restore game/assets/scans ;;
	esac
done
