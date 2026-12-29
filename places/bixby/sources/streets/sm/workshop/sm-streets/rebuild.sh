#!/bin/sh
# the town again from its sources, with the photograph's tint, then what stands beside its streets
W=$HOME/Wanderlust-native/work/sm-streets; E=$HOME/Wanderlust-native/work/dewey-engine; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; PY=$HOME/Wanderlust-native/tools/py/bin/python3
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $E
$PY -m tools.streets.build $P/sources/streets/sm $P/game/data/story/sm $P/sources/streets/sm/rules.json $P/sources/streets/sm/changes.json 2>&1 | tail -3
$PY -m tools.streets.coloured $P/game/data/story/sm $W/photo/naip2022 --pixels 128 --known road=0.113,0.122,0.125 pavement=0.325,0.295,0.25 kerb=0.31,0.29,0.255 path=0.3 2>&1 | tail -2
$PY $P/sources/streets/sm/plants.py $E $W/pw lanes; $PY $P/sources/streets/sm/plants.py $E $W/pw place; $PY $P/sources/streets/sm/street.py $E $W
$PY -m tools.kerbside.street $P/sources/streets/sm/street.json $P/game/data/story/sm $P/game/data/story/sm_street
