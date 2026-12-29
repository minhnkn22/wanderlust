#!/bin/sh
# rec.sh WORKTREE: the page that is there: its shaders recorded anew, both journeys checked (round.sh without the build). Run it as HEAVY_LIMIT=5400 heavy.sh sh rec.sh WORKTREE.
W=$HOME/Wanderlust-native/work/story; cd "$1" || exit 1
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT ATUM
RUN= sh places/bixby/tools/story_record.sh "$W/page" || exit 1
sh $W/check.sh "$1"; cp $W/check.json /tmp/check_story.json; sh $W/check.sh "$1" road; echo "REC DONE $(date)"
