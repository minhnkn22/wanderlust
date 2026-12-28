#!/bin/sh
# the whole town again from its sources (4 minutes), then plants and street things: rebuild.sh [nobuild]
X=$HOME/Wanderlust-native/work/sm-sea; E=$HOME/Wanderlust-native/work/dewey-engine; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; S=$P/sources/streets/sm; G=$P/game/data/story
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $E
if [ "$1" != nobuild ]; then
[ "$1" = traced ] || python3 $S/trace_sea.py | tail -1 | cut -c1-80
python3 -m tools.streets.build $S $G/sm $S/rules.json $S/changes.json 2>&1 | tail -1
python3 -m tools.streets.coloured $G/sm $X/photo/naip2022 --pixels 128 --known road=0.113,0.122,0.125 concrete_road=0.34,0.335,0.32 pavement=0.325,0.295,0.25 kerb=0.31,0.29,0.255 path=0.3 2>&1 | tail -2
fi
for l in "" olympic shore; do python3 $S/plants.py $E $X/pw lanes $l & done; wait
mkdir -p $X/pw/pw; ln -sfn ../lanes.npz $X/pw/pw/lanes.npz
python3 $S/plants.py $E $X/pw place & 
python3 $S/street.py $E $HOME/Wanderlust-native/work/sm-streets & for l in olympic shore; do python3 $S/street.py $E $X/pw $l & done; wait
python3 -m tools.kerbside.street $S/street.json $G/sm $G/sm_street & for l in olympic shore; do python3 -m tools.kerbside.street $S/$l/street.json $G/sm $G/sm_street_$l & done; wait
PYTHONPATH=$E python3 -m tools.streets.bank $S/bluff.json $G/sm $G/sm_bluff & GAME=$G python3 $S/sea.py $E $X & wait
# The heights of the bluff lie beside the plants' keeper too; the rest of it travels later.
cp $G/sm_bluff/bank.json $G/sm_bluff/bank.bin $G/sm_streets/
