#!/bin/sh
# again.sh WORKTREE: round.sh without its build: the shaders of the page that is there recorded anew, both journeys checked. Run it through heavy.sh with HEAVY_LIMIT=5400.
W=$HOME/Wanderlust-native/work/story; H=$HOME/Wanderlust-native/tools/heavy.sh; cd "$1" || exit 1
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT ATUM
RUN=$H sh places/bixby/tools/story_record.sh "$W/page" || exit 1
sh $W/check.sh "$1"; cp $W/check.json /tmp/check_story.json; sh $W/check.sh "$1" road; echo ROUND DONE
