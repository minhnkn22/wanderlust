#!/bin/sh
# solid.sh [way|sea|things]...: tests/streets_solid.gd side by side, headless, on a game of links of its own: no heavy lock needed
. ~/Wanderlust-native/tools/build-1480c48.env; P=${BIXBY:-$HOME/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby}; F=$HOME/Wanderlust-native/work/sm-sea/links; E=$HOME/Wanderlust-native/work/dewey-engine
mkdir -p $F/assets/cars; for f in $P/game/*; do n=$(basename $f); case $n in addons|assets) ;; *) ln -sfn $f $F/$n;; esac; done; ln -sfn $E/addons $F/addons
for f in $P/game/assets/*; do n=$(basename $f); [ $n = cars ] || ln -sfn $f $F/assets/$n; done
for f in $P/game/assets/cars/*; do n=$(basename $f); e=$E/assets/cars/$n; [ -d $e ] || e=$f; ln -sfn $e $F/assets/cars/$n; done
timeout 200 $GODOT --headless --path $F --import 2>&1 | grep -E "SCRIPT ERROR" | head -3
for a in $*; do (timeout 420 $GODOT --headless --path $F --script $P/tests/streets_solid.gd -- $a > /tmp/solid_$a.log 2>&1; echo "rc $?" >> /tmp/solid_$a.log) & done; wait
for a in $*; do echo "== $a"; grep -vE "^Godot|^$" /tmp/solid_$a.log | cut -c1-900 | tail -12; done
