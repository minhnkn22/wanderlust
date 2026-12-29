#!/bin/sh
# houses.sh LEG: its houses, measured and dressed
X=$HOME/Wanderlust-native/work/sm-sea; export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $HOME/Wanderlust-native/work/dewey-engine
[ -f $X/src/$1/edges.json ] || echo '{"edges":[],"hedges":[]}' > $X/src/$1/edges.json
python3 -m tools.houses.scattered $X/src/$1/houses.json $X/houses_$1 2>&1 | tail -4; ls -la $X/houses_$1 | awk '{print $5,$9}'
