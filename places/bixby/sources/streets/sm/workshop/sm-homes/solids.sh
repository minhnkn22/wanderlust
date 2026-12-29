#!/bin/sh
# solids.sh REV|tree OUT: the real colliders of that commit (or of the tree) in OUT.bin, and its lanes in OUT.json
. ~/Wanderlust-native/tools/build-1480c48.env; R=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d; H=$HOME/Wanderlust-native/work/sm-homes; mkdir -p $H/rev
if [ $1 = tree ]; then G=$R/places/bixby/game; else G=$H/rev/$1; if [ ! -d $G ]; then mkdir -p $G.t; git -C $R archive $1 places/bixby/game | tar x -C $G.t; mv $G.t/places/bixby/game $G; fi; fi
F=$H/rev/links_$2; [ $1 = tree ] && F=$HOME/Wanderlust-native/work/sm-sea/links; mkdir -p $F; [ $1 = tree ] || for f in $G/*; do ln -sfn $f $F/$(basename $f); done
T=$R/places/bixby/tests/solids.gd; timeout 100 $GODOT --headless --path $F --import 2>&1 | grep -E "SCRIPT ERROR" | head -3
timeout 300 $GODOT --headless --path $F --script $T -- $H/rev/$2.bin 2>&1 | grep -E "ERROR|SOLIDS" | head -5; cp $F/data/story/sm/network.json $H/rev/$2.json
