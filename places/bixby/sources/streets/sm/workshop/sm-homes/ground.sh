#!/bin/sh
# ground.sh: the town's ground and its colours again (3 minutes); nothing that stands on it changes
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; X=$HOME/Wanderlust-native/work/sm-sea; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; S=$P/sources/streets/sm; G=$P/game/data/story; cd $HOME/Wanderlust-native/work/dewey-engine
shasum $G/sm/levels.bin $G/sm/network.json; time python3 -m tools.streets.build $S $G/sm $S/rules.json $S/changes.json 2>&1 | tail -1 | cut -c1-300; shasum $G/sm/levels.bin $G/sm/network.json; du -sh $G/sm
sh $HOME/Wanderlust-native/work/sm-homes/colour.sh
