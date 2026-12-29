#!/bin/sh
# six.sh: all six stretches drawn in the copy snap3, and the check of the lanes there
R=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; T=$HOME/Wanderlust-native/work/snap3; P=$HOME/Wanderlust-native/tools/py/bin/python3; cd $HOME/Wanderlust-native/work/sm-homes
for f in sources/streets/sm game/data/story/sm_plants game/data/story/sm_streets game/data/story/sm; do rsync -a $R/$f/ $T/$f/; done
sed -i '' 's/^SHOWS = .*/SHOWS = ("1", "2", "3", "4", "5", "6")/' $T/sources/streets/sm/homes.py
(cd $T/sources/streets/sm; $P -W ignore homes.py $HOME/Wanderlust-native/work/dewey-engine $HOME/Wanderlust-native/work/sm-homes/six draw 1 2 3 4 5 6 2>&1 | tail -13)
sed "s#^R=.*#&; #; s#S=Path(R+\"/places/bixby/sources/streets/sm\")#S=Path(\"$T/sources/streets/sm\")#" lanecheck.py > lanecheck6.py; $P -W ignore lanecheck6.py
