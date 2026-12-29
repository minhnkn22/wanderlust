# one view under several airs: AIRS="a,h a,h" ; run through heavy.sh
. ~/Wanderlust-native/tools/build-1480c48.env; W=$HOME/Wanderlust-native/work; P=/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby
for a in .06,0 .12,0 .12,.6 .2,0 .2,.6 .3,.5; do timeout 60 $GODOT --path $W/dewey-room/stage --script $P/tests/streets_views.gd -- $W/sm-streets/shots air=$a eye=236,1.25,1062,200,1.25,1012 2>&1 | grep "^fp"; cp $W/sm-streets/shots/free0_fp.jpg $W/sm-homes/air_$a.jpg; done
