#!/bin/sh
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; cd ~/wanderlust; rm -f ~/Wanderlust-native/work/hw-build/MalibuOne/_*.gd
MALIBU_CACHE=~/Wanderlust-native/tools/scenery-wide node godot/build.mjs ~/Wanderlust-native/work/hw-build > /tmp/fbuild.log 2>&1; echo "exit $?"; grep -n "Fronts\|Assert\|ERROR\|Error" /tmp/fbuild.log | cut -c1-250; tail -1 /tmp/fbuild.log | cut -c1-200
[ -n "$1" ] && sh ~/Wanderlust-native/work/audit/wide.sh $1 row
exit 0
