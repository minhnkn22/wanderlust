#!/bin/sh
# count3.sh: draws with the shadow of plain houses up to 45 m (as it is) and up to 60 m
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; D=$HOME/Wanderlust-native/work/sm-sea/links; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
ln -sfn $B/game/data $D/data
for S in $B/game/story $PWD/ab60/story; do ln -sfn $S $D/story; echo "== $S" | tail -c 30; for K in ${@:-60 90 124 156 200 260}; do echo metre $((K*5)); timeout 90 $GODOT --path $D --rendering-method gl_compatibility --resolution 1280x720 --script $PWD/count2.gd -- $B/tests/streets_route.json $K 2>&1 | grep -E "COUNT|SCRIPT|Error" | head -20; done; done; ln -sfn $B/game/story $D/story
