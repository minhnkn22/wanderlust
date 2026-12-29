# after the lock is free again: what stands in the tree, two Godots at a time
cd ~/Wanderlust-native/work/sm-homes; PY=~/Wanderlust-native/tools/py/bin/python3; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; E=~/Wanderlust-native/work/dewey-engine
$PY moved.py 1710 2140 | cut -c1-120; $PY sheet6.py 5 sheet5.jpg web_5 1800 1880 2040; tar c -C $B/game/data/story sm_homes_5 | gzip -9 | wc -c; wc -c < $B/game/data/story/sm_streets/yards.bin
(cd $B; timeout 110 $PY tests/homes_once.py $E 2>&1 | cut -c1-130) &
(sh solids.sh tree now5; cd $B; timeout 60 $PY tests/envelope.py $E ~/Wanderlust-native/work/sm-homes/rev/now5.bin 2>&1 | tail -4) &
(sh ../sm-streets/story.sh 2>&1 | grep -E "FAIL|STORY OK|SCRIPT|rc" | cut -c1-200) & wait
sh ../sm-sea/solid.sh way sea 2>&1 | grep -E "SOLID|rc|FAIL|near"
sh ../sm-streets/saves.sh 2>&1 | cut -c1-160
