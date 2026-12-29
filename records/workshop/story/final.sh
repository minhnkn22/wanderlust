#!/bin/sh
# final.sh WORKTREE ROUND_PID LOG: once the round has written its list of shaders, its own check of the older page is skipped; the page is built with that list and checked.
W=$HOME/Wanderlust-native/work/story; H=$HOME/Wanderlust-native/tools/heavy.sh; cd "$1" || exit 1
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT ATUM
until grep -q "programs," "$3"; do kill -0 "$2" 2>/dev/null || { echo "the round ended without a list"; tail -4 "$3"; exit 1; }; sleep 2; done
sleep 1
for c in $(pgrep -P "$2"); do for d in $(pgrep -P "$c"); do pkill -P "$d"; kill "$d"; done; done 2>/dev/null
kill "$2" 2>/dev/null; for c in $(pgrep -P "$2"); do kill "$c"; done 2>/dev/null
echo "list recorded $(date)"; ls -l places/bixby/tools/story_programs.json.xz
$H $HOME/Wanderlust-native/tools/py/bin/python3 places/bixby/tools/story_web.py --out "$W" --template $HOME/Wanderlust-native/work/web/tpl/web_nothreads_release.zip > $W/build.log 2>&1 || { tail -5 $W/build.log; echo "NO PAGE"; exit 1; }
tail -3 $W/build.log
sh $W/check.sh "$1"; cp $W/check.json /tmp/check_story.json; sh $W/check.sh "$1" road; echo "FINAL DONE $(date)"
