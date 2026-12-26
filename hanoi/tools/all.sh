#!/bin/sh
# Everything from sources/ to a game that can be played, in about nine minutes:
#   PYTHON=... GODOT=... [ENGINE=clone of Atum World] sh tools/all.sh
# Python as for tools/town.sh, with opencv and scipy: try.json names the versions. Node for the streets. ENGINE is only asked for where the shared cars are missing.
# Not made here, because they lie in the repository: stand-ins for vehicles (tools/stand_ins.py), scans and plants (tools/green_scans.sh) and people (atum/tools/people/crowd.py, sources/people).
set -eu
cd "$(dirname "$0")/.."
: "${PYTHON:=python3}" "${GODOT:=godot}"
step() { echo "== $1"; }
# A build writes nothing that Git holds, or the next `git pull` refuses.
held() { git status --porcelain --untracked-files=no -- . 2>/dev/null || :; }
before=$(held)

step 'what the pin names and git leaves out: cars, scooters, finish, people'
"$PYTHON" engine.py >/dev/null 2>&1 || "$PYTHON" engine.py fill "${ENGINE:?is needed for the shared cars}"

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

step 'number plates'
for kind in private trade motorcycle own showroom; do "$PYTHON" atum/tools/vehicles/plates.py "sources/plates/$kind.json" "game/data/plates/$kind"; done

step 'the round of the buses, by the new lanes, and where people park on the road'
"$GODOT" --headless --path game --import >/dev/null 2>&1 || :
"$GODOT" --headless --path game --script "$PWD/tools/buses.gd"
"$GODOT" --headless --path game --script "$PWD/tools/parking.gd"
step 'whether all of it stands on firm ground'
"$GODOT" --headless --path game --script "$PWD/atum/tools/play/checks/stands.gd" -- --set res://data/ground/set.json --sunk ball:0.3 --leave kerb_high
[ "$(held)" = "$before" ] || { echo "WRONG: the build has changed files that Git holds:"; held; }
echo "Done. $GODOT --path game"
