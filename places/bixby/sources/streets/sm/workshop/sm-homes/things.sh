#!/bin/sh
# things.sh: asphalt, then trees and posts by the lanes as they lie now, then what the game shows of the posts
P=$HOME/Wanderlust-native/tools/py/bin/python3; A=$HOME/Wanderlust-native/work/dewey-engine; X=$HOME/Wanderlust-native/work/sm-sea; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; cd $B/sources/streets/sm
for l in "" olympic shore; do $P -W ignore plants.py $A $X/pw lanes $l & done; wait
$P -W ignore plants.py $A $X/pw place 2>&1 | cut -c1-400
for l in "" olympic shore; do (k=$X/pw; [ -z "$l" ] && k=$HOME/Wanderlust-native/work/sm-streets && cp $X/pw/lanes.npz $k/pw/lanes.npz; $P -W ignore street.py $A $k $l 2>&1 | tail -3 | cut -c1-500; d=$B/sources/streets/sm/$l; n=sm_street${l:+_$l}; cd $A; $P -m tools.kerbside.street $d/street.json $B/game/data/story/sm $B/game/data/story/$n | tail -1 | cut -c1-200) & done; wait
