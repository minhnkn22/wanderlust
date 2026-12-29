#!/bin/sh
. ~/Wanderlust-native/tools/build-1480c48.env; cd ~/Wanderlust-native/work/sm-homes; D=$HOME/Wanderlust-native/work/sm-sea/links
for P in $HOME/Wanderlust-native/work/snap3 /Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; do
for f in data story; do ln -sfn $P/game/$f $D/$f; done; echo "== $P" | cut -c1-60; for K in 60 90 124 156 200 260; do echo metre $((K*5)); timeout 90 $GODOT --path $D --rendering-method gl_compatibility --resolution 1280x720 --script $PWD/count2.gd -- $P/tests/streets_route.json $K 2>&1 | grep -E "COUNT|SCRIPT|Error" | head -60; done; done
