W=$HOME/Wanderlust-native/work/hw
/bin/rm -r $W/story/page $W/story/game 2>/dev/null
F=$(df -m / | tail -1 | awk "{print \$4}"); echo "free $F MB"; [ "$F" -ge 5000 ] || { echo "TOO LITTLE DISK"; exit 1; }
sh $W/page.sh | tail -3
mkdir -p $W/slab
sh $W/mem.sh slab_on --mode full-road --speed 110 --joins big_sur --shots $W/slab/on --probe 0.42,0.32 | tail -5
sh $W/mem.sh slab_bare --mode full-road --speed 110 --joins big_sur --shots $W/slab/bare --probe 0.42,0.32 --bare | tail -3
cd $REPO && export ATUM=$PWD/places/bixby/atum && mkdir -p $W/mem/slab_pub && HEAVY_LIMIT=3000 $HOME/Wanderlust-native/tools/heavy.sh node places/bixby/tools/road_memory.mjs --page $HOME/Wanderlust-native/play-browser/page/story --out $W/mem/slab_pub --dpr 1 --mode full-road --speed 110 --joins big_sur --shots $W/slab/pub > $W/mem/slab_pub/out.txt 2>&1; echo "pub exit $?"
echo S1 DONE
