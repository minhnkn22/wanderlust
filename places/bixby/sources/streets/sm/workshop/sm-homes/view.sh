#!/bin/sh
# view.sh NAME VIEWS...: copies the houses and looks at them; NAME.jpg
cd $HOME/Wanderlust-native/work/sm-homes; N=$1; shift; G=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story/sm_homes; mkdir -p see2; cp $G/homes.* see1/ground.bin see2/; rm -f ${N}_*.png
sh see.sh $PWD/see2 $PWD/$N "$@"; ~/Wanderlust-native/tools/py/bin/python3 sheet4.py $N.jpg ${N}_?.png; echo done $N
