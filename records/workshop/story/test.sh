#!/bin/sh
# The story's own test, without a window. test.sh WORKTREE
. ~/Wanderlust-native/tools/build-1480c48.env
cd "$1/places/bixby" && $HOME/Wanderlust-native/tools/heavy.sh sh -c "timeout 90 $GODOT --headless --path game -s ../tests/story.gd 2>&1 | grep 'FAIL\|OK\|SCRIPT ERR'"
