#!/bin/sh
# once.sh WORKTREE: the page built with the list of shaders that is there, and both journeys checked. ATUM: the engine's checkout.
W=$HOME/Wanderlust-native/work/story; H=$HOME/Wanderlust-native/tools/heavy.sh; cd "$1" || exit 1
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT ATUM
$H $HOME/Wanderlust-native/tools/py/bin/python3 places/bixby/tools/story_web.py --out "$W" --template $HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip > $W/build.log 2>&1 || { tail -5 $W/build.log; echo "NO PAGE"; exit 1; }
tail -3 $W/build.log
sh $W/check.sh "$1"; cp $W/check.json /tmp/check_story.json; sh $W/check.sh "$1" road; echo "ONCE DONE $(date)"
