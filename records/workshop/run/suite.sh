# Atum World's whole suite
cd ~/anka-world; . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT PATH=~/Wanderlust-native/tools/py/bin:$PATH; L=~/Wanderlust-native/work/logs; mkdir -p $L
sh tests/run.sh > $L/suite.log 2>&1; echo "suite $?"; grep -n "SKIP\|ERROR\|FAIL" $L/suite.log | head -20; tail -3 $L/suite.log
