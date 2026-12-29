#!/bin/sh
# look.sh [gl] ARGS of streets_views.gd: pictures in shots/, with the engine of my branch
W=$HOME/Wanderlust-native/work/sm-streets; D=$HOME/Wanderlust-native/work/dewey-room; P=${BIXBY:-/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby}
[ -f $W/rebuild ] && rm $W/rebuild && sh $W/rebuild.sh
. ~/Wanderlust-native/tools/build-1480c48.env; mkdir -p $W/shots; M=; if [ "$1" = gl ]; then M="--rendering-method gl_compatibility"; shift; fi
sh $D/stage.sh $P/game; rsync -a --delete $HOME/Wanderlust-native/work/dewey-engine/addons $D/stage/
for c in $HOME/Wanderlust-native/work/dewey-engine/assets/cars/*; do cp $c/far.glb.bin $c/plain.glb.bin $D/stage/assets/cars/$(basename $c)/; done
timeout 300 $GODOT --headless --path $D/stage --import 2>&1 | grep -E "ERROR|SHADER" | grep -v main.tscn | head -8
timeout 110 $GODOT --path $D/stage $M --script $P/tests/streets_views.gd -- $W/shots "$@" 2>&1 | grep -vE "^Godot|^$|^OpenGL|^Metal|^ *[0-9]+: |^ +[0-9]+ \|" | cut -c1-240 | head -40
