#!/bin/sh
# town.sh: only the town and its colours, into a copy, then swapped in whole
X=$HOME/Wanderlust-native/work/sm-sea; E=$HOME/Wanderlust-native/work/dewey-engine; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; S=$P/sources/streets/sm; G=$P/game/data/story
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $E; python3 $S/trace_sea.py | cut -c1-60
python3 -m tools.streets.build $S $X/town $S/rules.json $S/changes.json 2>&1 | tail -2
python3 -m tools.streets.coloured $X/town $X/photo/naip2022 --pixels 128 --known road=0.113,0.122,0.125 concrete_road=0.29,0.285,0.27 pavement=0.33 kerb=0.33 path=0.3 2>&1 | tail -1 | cut -c1-300
rsync -a --delete --checksum $X/town/ $G/sm/; echo done
