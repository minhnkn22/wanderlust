cd ~/Wanderlust-native/work/dewey-engine; . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; W=~/Wanderlust-native/work/sm-streets
export PATH=$HOME/Wanderlust-native/tools/py/bin:$PATH
for p in streets things; do ~/Wanderlust-native/tools/heavy.sh sh tests/run.sh $p > $W/part9_$p.log 2>&1; echo "$p rc $?" >> $W/part9.log; done
