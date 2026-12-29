#!/bin/sh
# st.sh WORKTREE [TEST]: one headless story test, about two minutes.
. ~/Wanderlust-native/tools/build-1480c48.env; cd "$1/places/bixby" || exit 1; T=${2:-story}
perl -e 'alarm 240; exec @ARGV' $GODOT --headless --path game --script ../tests/$T.gd > /tmp/t_$T.log 2>&1
grep -E " OK|FAIL|SCRIPT ERROR|Parse Error|leave before" /tmp/t_$T.log | sort | uniq -c | sort -rn | head -6
