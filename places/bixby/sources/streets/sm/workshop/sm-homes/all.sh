cd /Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm; P=$HOME/Wanderlust-native/tools/py/bin/python3; A="$HOME/Wanderlust-native/work/dewey-engine $HOME/Wanderlust-native/work/sm-homes"
# all.sh STRETCH...: houses and gardens again
$P -W ignore homes.py $A draw ${@:-1} 2>&1 | tail -15
cd $HOME/Wanderlust-native/work/dewey-engine; B=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby; $P -m tools.houses.dress ../sm-homes/houses_left.json $B/sources/streets/sm/houses_styles.json ../sm-homes/left >/dev/null; cp ../sm-homes/left/{index.json,records.bin,roofs.bin,boxes.bin,styles.json} $B/game/data/story/sm_houses/
