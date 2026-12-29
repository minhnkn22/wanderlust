# bake of the block and build of the town side by side, then colours, then pictures of the seam
cd ~/Wanderlust-native/work/sm-streets
sh ~/Wanderlust-native/work/dewey-room/bake.sh > bake.log 2>&1 & sh town.sh > town.log 2>&1; wait
sh colours.sh > colours.log 2>&1; tail -2 bake.log; head -1 town.log; cat colours.log
