#!/bin/sh
# One turn of road_memory.mjs on hw/story/page: sh mem.sh NAME args...
W=$HOME/Wanderlust-native/work/hw; N=$1; shift
cd $REPO || exit 1
export ATUM=$PWD/places/bixby/atum; mkdir -p $W/mem/$N
HEAVY_LIMIT=3000 $HOME/Wanderlust-native/tools/heavy.sh node places/bixby/tools/road_memory.mjs --page $W/story/page --out $W/mem/$N --dpr 1 "$@" > $W/mem/$N/out.txt 2> $W/mem/$N/err.txt
echo "$N exit $?"; grep -v "texByFmt\|^    onward\|exts:" $W/mem/$N/out.txt | cut -c1-330 | head -60
