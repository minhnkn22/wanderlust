#!/bin/sh
# roll.sh STRETCH...: after `all.sh STRETCH`: the ground of the town, then houses and gardens of these again on it
cd $HOME/Wanderlust-native/work/sm-homes
sh ground.sh > ground2.log 2>&1; sh all.sh "$@"
$HOME/Wanderlust-native/tools/py/bin/python3 feet.py "" "$@" 2>/dev/null
