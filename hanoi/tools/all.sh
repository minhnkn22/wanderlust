#!/bin/sh
# Everything from sources/ to a game that can be played, in about nine minutes:
#   PYTHON=... GODOT=... [ENGINE=clone of Atum World] sh tools/all.sh
# Python as for tools/town.sh, with opencv, scipy, trimesh and meshoptimizer. Node for the streets. ENGINE is only asked for where the shared cars are missing.
# Not made here, because they lie in the repository: scans and plants (tools/green_scans.sh) and people (atum/tools/people/crowd.py, sources/people).
set -eu
cd "$(dirname "$0")/.."
: "${PYTHON:=python3}" "${GODOT:=godot}"
step() { echo "== $1"; }

step 'the shared cars and scooters'
for one in cars/model_y cars/volvo_s90 cars/defender_110 cars/wrangler_jk \
  cars/vinfast_vf3 cars/vinfast_vf5 cars/vinfast_vf6 cars/vinfast_vf7 cars/vinfast_vf8 cars/vinfast_vf9 cars/vinfast_vfe34 cars/vinfast_vfe34_taxi cars/vinfast_herio cars/vinfast_vinbus cars/vinfast_limo cars/vinfast_limo_taxi cars/vinfast_minio cars/vinfast_minio_taxi cars/vinfast_ecvan bikes/vinfast_evo200 bikes/vinfast_klara_s bikes/vinfast_evo_grand bikes/vinfast_theon_s bikes/vinfast_vento_s; do
  [ -f "game/assets/$one/sheet.json" ] || "$PYTHON" engine.py add "${ENGINE:?is needed for the shared cars}" "assets/$one"
done

for one in finish/common finish/tropical_city skies/decks sand/beach goods/shops people/lookout; do
  [ -d "game/assets/$one" ] || "$PYTHON" engine.py add "${ENGINE:?is needed for the finish}" "assets/$one"
done

step 'streets, houses and lanes, from the map and its corrections'
PYTHON=$PYTHON sh tools/town.sh
step 'footways, and stops if Overture'"'"'s layer is given in LAYER'
"$PYTHON" tools/paths.py ${LAYER:+"$LAYER"}

step 'what lies and grows on the ground'
"$PYTHON" tools/green.py
step 'street furniture, clear of what grows'
"$PYTHON" tools/furniture.py
step 'fronts, roofs, aged ground, litter and scooters: this place over a finish pack'
"$PYTHON" tools/dress.py

step 'number plates, and shapes for vehicles that nobody has built yet'
for kind in private trade motorcycle own; do "$PYTHON" atum/tools/vehicles/plates.py "sources/plates/$kind.json" "game/data/plates/$kind"; done
"$PYTHON" tools/stand_ins.py

step 'the round of the buses, by the new lanes'
"$GODOT" --headless --path game --import >/dev/null 2>&1 || :
"$GODOT" --headless --path game --script "$PWD/tools/buses.gd"
step 'whether all of it stands on firm ground'
"$GODOT" --headless --path game --script "$PWD/tools/green_check.gd"
echo "Done. $GODOT --path game"
