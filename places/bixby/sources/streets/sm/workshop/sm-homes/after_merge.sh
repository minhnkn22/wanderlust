cd ~/Wanderlust-native/work/sm-homes; PY=~/Wanderlust-native/tools/py/bin/python3; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; E=~/Wanderlust-native/work/dewey-engine
. ~/Wanderlust-native/tools/build-1480c48.env
(cd $B; timeout 110 $PY tests/homes_once.py $E 2>&1 | grep -c "  ok"; timeout 60 $PY tests/story_parcels.py 2>&1 | tail -2 | cut -c1-200)
sh ../sm-streets/story.sh 2>&1 | grep -E "FAIL|STORY OK|SCRIPT|rc" | cut -c1-200
F=~/Wanderlust-native/work/sm-streets/full
(timeout 280 $GODOT --headless --path $F --script $B/tests/story_defer.gd > /tmp/defer5.log 2>&1; echo "defer rc $?"; grep -E "FAIL|OK" /tmp/defer5.log | tail -3 | cut -c1-200) &
sh ../sm-streets/saves.sh 2>&1 | grep -E "==|OK|FAIL" | cut -c1-160 & wait
sh ../sm-sea/solid.sh way sea | grep -E "SOLID|FAIL|rc"
