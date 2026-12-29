cd $HOME/Wanderlust-native/work/sm-homes
sh all.sh 1 2 3 4 5 6 | grep outlines
sh roll.sh 1 2 3 4 5 6
for n in 1 2 3 4 5 6; do echo "== $n"; $HOME/Wanderlust-native/tools/py/bin/python3 feet.py "" $n; done
