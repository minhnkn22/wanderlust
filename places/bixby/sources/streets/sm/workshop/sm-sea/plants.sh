#!/bin/sh
# plants.sh LEG STEP...
X=$HOME/Wanderlust-native/work/sm-sea; export GAME=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; L=$1; shift; cd /Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm
[ $L ] && [ -f $X/houses_$L/houses.json ] && cp $X/houses_$L/houses.json $L/houses_measured.json
for s in "$@"; do echo "== $s"; python3 plants.py $HOME/Wanderlust-native/work/dewey-engine $X/pw $s $L 2>&1 | tail -4 || exit 1; done
