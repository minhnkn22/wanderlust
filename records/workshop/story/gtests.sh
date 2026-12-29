#!/bin/sh
# gtests.sh WORKTREE: the story's headless tests, two at a time, about two minutes and a half.
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; cd "$1/places/bixby" || exit 1
one() { perl -e 'alarm 240; exec @ARGV' $GODOT --headless --path game --script ../tests/$1.gd > /tmp/t_$1.log 2>&1; echo "$1: $(grep -E " OK|: PASS|FAIL|SCRIPT ERROR|Parse Error" /tmp/t_$1.log | grep -v get_image | head -6)"; }
(one story; one traveller) & (one saves; one trip; one traveller_breaks; one pull_in; one fort_point; one start; one story_defer) & wait; python3 tests/story_parcels.py | tail -1
