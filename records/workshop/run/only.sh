# Some native tests, three at a time: only.sh NAME...
cd ~/wanderlust; . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT; L=~/Wanderlust-native/work/logs/only; mkdir -p $L
P=${GAME:-$HOME/Wanderlust-native/work/hw-build/MalibuOne}
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c "node godot/check.mjs $P --only {} > $L/{}.log 2>&1 && echo 'ok   {}' || echo 'FAIL {}'"
for t in "$@"; do grep -A12 "ERROR:" $L/$t.log | grep -v "GDScript backtrace\|push_error\|check (" | head -${LINES_:-6}; done
