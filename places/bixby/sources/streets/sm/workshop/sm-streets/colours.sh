cd ~/Wanderlust-native/work/dewey-engine; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; W=~/Wanderlust-native/work/sm-streets
A=; [ -f $W/above.npz ] && A=$W/above.npz
~/Wanderlust-native/tools/py/bin/python3 -m tools.streets.coloured $B/game/data/story/sm $W/photo/naip2022 $A --pixels 128 --known road=0.113,0.122,0.125 pavement=0.33 kerb=0.33 path=0.3
