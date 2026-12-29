#!/bin/sh
# the parts of `tests/run.sh country` that this work touches
. ~/Wanderlust-native/tools/build-1480c48.env; export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd ~/Wanderlust-native/work/dewey-engine; W=$(mktemp -d); python3 tests/traced.py $W 2>&1 | grep -E "FAIL|Error|knows|second|all good"; python3 tests/homes.py $W 2>&1 | tail -12
$GODOT --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|SHADER ERR" | head
for one in sheet homes; do $GODOT --headless --path . --quit-after 600 --script tests/anka_$one.gd -- $W 2>&1 | grep -E "ANKA|FAIL|ERROR|at:" | head -8; done
