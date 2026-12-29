#!/bin/sh
# tp.sh: the Python tests of the street and house tools, beside each other
P=$HOME/Wanderlust-native/tools/py/bin/python3; cd $HOME/Wanderlust-native/work/dewey-engine; W=$(mktemp -d)
mkdir $W/a $W/b; ($P tests/streets.py $W/a 2>&1 | tail -4) & ($P tests/traced.py $W/b 2>&1 | grep -E "FAIL|Error|all good"; $P tests/homes.py $W/b 2>&1 | tail -7) & wait
