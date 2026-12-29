#!/bin/sh
# The story's own page from my worktree into hw/story, through the heavy slot.
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT
W=$HOME/Wanderlust-native/work/hw/story; H=$HOME/Wanderlust-native/tools/heavy.sh
cd $REPO || exit 1
HEAVY_LIMIT=3000 $H $HOME/Wanderlust-native/tools/py/bin/python3 places/bixby/tools/story_web.py --out "$W" --template $HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip 2>&1 | tail -40
du -sh $W/page; df -h ~ | tail -1 | awk '{print $4}'
