#!/bin/sh
# game.sh NAME eye=...: the same in the game's own town
[ -f $HOME/Wanderlust-native/work/sm-homes/redraw ] && mv $HOME/Wanderlust-native/work/sm-homes/redraw $HOME/Wanderlust-native/work/sm-homes/redrawn && sh $HOME/Wanderlust-native/work/sm-homes/leaves.sh && sh $HOME/Wanderlust-native/work/sm-homes/all.sh
cd $HOME/Wanderlust-native/work/sm-streets; N=$1; shift; rm -f shots/free*; sh look.sh "$@" | grep -vE "^sea|_fp.jpg$"; cd ../sm-homes; ~/Wanderlust-native/tools/py/bin/python3 sheet4.py $N.jpg $(ls ../sm-streets/shots/free*.jpg | head -6)
