#!/bin/sh
# grow.sh: laser trees, plants, packed, into the game
set -e; W=$HOME/Wanderlust-native/work/sm-streets; E=$HOME/Wanderlust-native/work/dewey-engine; PY=$HOME/Wanderlust-native/tools/py/bin/python3; O=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story/sm_plants/
. ~/Wanderlust-native/tools/build-1480c48.env; cd $E
if [ "$1" != placed ]; then rm -rf $W/plants; nice $PY -m tools.planting.grow ../sm-streets/sm_plants.json ~/Wanderlust-native/work/trees/leaves ../sm-streets/plants; fi
cd $W; [ "$1" = placed ] || rsync -a --delete --exclude 'trees.*' --exclude 'low.*' --exclude hedges.json plants/ $O
$PY place_plants.py
[ "$1" = placed ] || $GODOT --headless --path $E --script res://addons/anka_world/pictures_pack.gd -- $O 2>&1 | tail -3
du -sh $O
