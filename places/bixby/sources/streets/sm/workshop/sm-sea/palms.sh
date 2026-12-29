X=$HOME/Wanderlust-native/work/sm-sea; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; . ~/Wanderlust-native/tools/build-1480c48.env
cd ~/Wanderlust-native/work/dewey-engine; rm -rf $X/plants; ~/Wanderlust-native/tools/py/bin/python3 -m tools.planting.grow $B/sources/streets/sm/plants.json ~/Wanderlust-native/work/trees/leaves $X/plants 2>&1 | grep palm
$GODOT --headless --path $PWD --script res://addons/anka_world/pictures_pack.gd -- $X/plants 2>&1 | tail -3
rsync -a --delete --exclude 'trees.*' --exclude 'low.*' --exclude hedges.json $X/plants/ $B/game/data/story/sm_plants/
