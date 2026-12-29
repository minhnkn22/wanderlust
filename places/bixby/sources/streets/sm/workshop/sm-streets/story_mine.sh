# the story's own test with my engine, in a copy of its own that shares its files by hard link where it can
P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; S=$HOME/Wanderlust-native/work/sm-streets/stage_story; . ~/Wanderlust-native/tools/build-1480c48.env
mkdir -p $S; rsync -a --delete --exclude .godot --exclude addons $P/game/ $S/; rsync -a --delete $HOME/Wanderlust-native/work/dewey-engine/addons $S/
$GODOT --headless --path $S --import 2>&1 | grep ERROR | head -5
timeout 150 $GODOT --headless --path $S -s $P/tests/story.gd 2>&1 | grep -E -A6 "FAIL|OK|SCRIPT ERR|Parse|ERROR" | cut -c1-200 | head -40
