H=~/Wanderlust-native/tools/heavy.sh; W=~/Wanderlust-native/work/sm-streets; cd $W
$H sh story.sh > story.log 2>&1
. ~/Wanderlust-native/tools/build-1480c48.env; export GODOT PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH; cd ~/Wanderlust-native/work/dewey-engine
for p in streets country things; do $H sh tests/run.sh $p > $W/part_$p.log 2>&1; echo "$p rc $?"; done
tail -5 $W/story.log
