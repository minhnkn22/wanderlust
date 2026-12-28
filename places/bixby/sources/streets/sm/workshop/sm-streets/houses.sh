cd ~/Wanderlust-native/work/dewey-engine; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; P=~/Wanderlust-native/tools/py/bin/python3; O=$B/game/data/story/sm_houses
$P $B/sources/streets/sm/styles.py; mkdir -p $O
# "dress": only the walls anew, from the bodies that were measured before
if [ "$1" = dress ]; then $P -m tools.houses.dress $B/sources/streets/sm/houses_measured.json $B/sources/streets/sm/houses_styles.json $B/build/sm/houses | cut -c1-600
else $P -m tools.houses.scattered $B/sources/streets/sm/houses.json $B/build/sm/houses 2>&1 | tail -3; cp $B/build/sm/houses/houses.json $B/sources/streets/sm/houses_measured.json; fi
cp $B/build/sm/houses/{index.json,records.bin,roofs.bin,boxes.bin,styles.json} $O/; du -sh $O
