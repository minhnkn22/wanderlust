# fresh.sh CACHE ROOT: scenery baked again, then the game built from it.
cd ~/wanderlust; . ~/Wanderlust-native/tools/build-1480c48.env; L=~/Wanderlust-native/work/logs
node godot/export.mjs $1 > $L/bake.log 2>&1 && node godot/beach.mjs $1 >> $L/bake.log 2>&1 || { tail -5 $L/bake.log; exit 1; }
export MALIBU_CACHE=$1; node godot/build.mjs $2 > $L/build.log 2>&1 || { tail -8 $L/build.log; exit 1; }; tail -1 $L/build.log
