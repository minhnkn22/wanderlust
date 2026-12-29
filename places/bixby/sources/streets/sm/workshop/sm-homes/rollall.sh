cd $HOME/Wanderlust-native/work/sm-homes
while pgrep -f "homes.py ../dewey-engine . draw" >/dev/null; do sleep 2; done
tail -9 draw456.log
sh roll.sh 1 2 3 4 5 6
for n in 1 2 3 4 5 6; do echo "== $n"; tools=$HOME/Wanderlust-native/tools/py/bin/python3; $tools feet.py "" $n; done
