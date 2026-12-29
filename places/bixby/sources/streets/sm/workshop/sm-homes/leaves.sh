#!/bin/sh
# leaves.sh: the plants of the streets again, only their meshes and pictures; where they stand does not change
B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; G=$B/game/data/story/sm_plants; H=$HOME/Wanderlust-native/work/sm-homes
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/dewey-engine; ls -la $G/leaves.bin $G/far.bin; mkdir -p $H/plants
~/Wanderlust-native/tools/py/bin/python3 -m tools.planting.grow $B/sources/streets/sm/plants.json ~/Wanderlust-native/work/trees/leaves $H/plants 2>&1 | tail -4
$GODOT --headless --path $PWD --script res://addons/anka_world/pictures_pack.gd -- $H/plants 2>&1 | tail -3
ls $H/plants > $H/a.txt; ls $G | grep -vE "^(trees|low)\.|hedges.json" > $H/b.txt; diff $H/a.txt $H/b.txt && cp $H/plants/* $G/; ls -la $G/leaves.bin $G/far.bin
