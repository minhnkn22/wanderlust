# Only the part of tests/story.gd that goes to and fro on the way to the sea: seatest.sh WORKTREE
. ~/Wanderlust-native/tools/build-1480c48.env; cd $1/places/bixby
perl -e 'alarm 110; exec @ARGV' $GODOT --headless --path game --script ../tests/zz_sea.gd 2>&1 | grep -E "SEA |FAIL|SCRIPT ERROR|Parse" | grep -v get_image | head -24
