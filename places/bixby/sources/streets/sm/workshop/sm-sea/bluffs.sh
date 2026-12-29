#!/bin/sh
# bluff, ground, town, plants of the shore, street things, bank: after a change of bluff.py, ground.json or plants.py
X=$HOME/Wanderlust-native/work/sm-sea; E=$HOME/Wanderlust-native/work/dewey-engine; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; S=$P/sources/streets/sm; G=$P/game/data/story
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd $E; t0=$(date +%s); say(){ echo "-- $1 $(($(date +%s)-t0)) s"; }
python3 $S/bluff.py $E $X && say bluff && python3 -m tools.measuring.ground $S/ground.json $S/heights.npz && say ground && sh $X/plants.sh shore grow && say grow && sh $X/rebuild.sh && say all
