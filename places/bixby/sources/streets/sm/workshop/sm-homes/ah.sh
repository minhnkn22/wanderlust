#!/bin/sh
# ah.sh: tests/traced.py, homes.py, then sheet and homes in Godot; W is kept for the next call
. ~/Wanderlust-native/tools/build-1480c48.env; export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd ~/Wanderlust-native/work/dewey-engine; W=/tmp/ah; mkdir -p $W; [ -d $W/avenue_town ] || python3 tests/traced.py $W 2>&1 | tail -1; python3 tests/homes.py $W 2>&1 | grep -E "PASS|Error"
timeout 200 $GODOT --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|SHADER ERR" | head
for one in sheet homes; do timeout 120 $GODOT --headless --path . --quit-after 600 --script tests/anka_$one.gd -- $W 2>&1 | grep -E "ANKA|FAIL|ERROR|at:" | head -8; done
