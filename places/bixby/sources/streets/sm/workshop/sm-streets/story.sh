# the whole game by links, with ENGINE's addons (default: my branch)
. ~/Wanderlust-native/tools/build-1480c48.env; P=${BIXBY:-$HOME/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby}; F=$HOME/Wanderlust-native/work/sm-streets/full; A=${1:-$HOME/Wanderlust-native/work/dewey-engine/addons}
rm -rf $F; mkdir -p $F; for f in $P/game/*; do n=$(basename $f); [ $n = addons ] || ln -sfn $f $F/$n; done; ln -sfn $A $F/addons
# the cars of my engine, the rest of the assets of the game
rm -f $F/assets; mkdir -p $F/assets/cars; for f in $P/game/assets/*; do n=$(basename $f); [ $n = cars ] || ln -sfn $f $F/assets/$n; done
for f in $P/game/assets/cars/*; do n=$(basename $f); e=$(dirname $A)/assets/cars/$n; [ -d $e ] || e=$f; ln -sfn $e $F/assets/cars/$n; done
timeout 300 $GODOT --headless --path $F --import 2>&1 | grep -E "SCRIPT ERROR|SHADER" | head -5
L=$HOME/Wanderlust-native/work/sm-streets/story_all.log; rm -f $L; date
timeout 280 $GODOT --headless --path $F --script $P/tests/story.gd > $L 2>&1; echo rc $?; grep -nE "PASS|FAIL|STORY|SCRIPT ERROR|^ERROR" $L | grep -v 'is not imported' | cut -c1-220 | head -30; du -sh $F
