#!/bin/sh
# count4.sh K...: at the places K*5 m, as it was at f4cf8513 (base2) and as it is
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; D=$HOME/Wanderlust-native/work/sm-sea/links; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
for S in $PWD/${BASE:-base2}/places/bixby/game $B/game; do ln -sfn $S/story $D/story; ln -sfn $S/data $D/data; echo "== $S" | tail -c 40; timeout 240 $GODOT --path $D --rendering-method gl_compatibility --resolution 1280x720 --script $PWD/count4.gd -- $B/tests/streets_route.json "$@" 2>&1 | grep -E "COUNT|SCRIPT|Parse|rror" | head -40; done; ln -sfn $B/game/story $D/story; ln -sfn $B/game/data $D/data
