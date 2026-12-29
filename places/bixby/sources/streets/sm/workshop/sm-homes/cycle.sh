#!/bin/sh
# cycle.sh: town, things, houses, until the outlines of the houses are those that the town was built with; colours at the end
cd $HOME/Wanderlust-native/work/sm-homes; D=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm/homes/drawn.json
sh all.sh 1 2 3 4 5 6 7; for i in 1 2 3; do a=$(shasum < $D); echo "== $i"; sh town.sh 2>&1 | grep -vE "^$|user|sys"; sh things.sh; sh all.sh 1 2 3 4 5 6 7; b=$(shasum < $D); [ "$a" = "$b" ] && break; done; sh colour.sh; echo DONE
