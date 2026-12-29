#!/bin/sh
# count1.sh K...: draws at the places K*5 m in the tree as it is
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; D=$HOME/Wanderlust-native/work/sm-sea/links; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
ln -sfn $B/game/story $D/story; ln -sfn $B/game/data $D/data; timeout 240 $GODOT --path $D --rendering-method gl_compatibility --resolution 1280x720 --script $PWD/count4.gd -- $B/tests/streets_route.json "$@" 2>&1 | grep -E "COUNT|SCRIPT|Parse" | head -40
