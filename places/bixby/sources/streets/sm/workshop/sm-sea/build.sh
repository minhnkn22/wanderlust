#!/bin/sh
# the town from src/, into town/
X=$HOME/Wanderlust-native/work/sm-sea; export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $HOME/Wanderlust-native/work/dewey-engine; t0=$(date +%s)
python3 $X/src/trace_sea.py >/dev/null && python3 -m tools.streets.build $X/src ${1:-$X/town} $X/src/rules.json $X/src/changes.json 2>&1 | tail -6 | cut -c1-900; echo "$(($(date +%s)-t0)) s"
