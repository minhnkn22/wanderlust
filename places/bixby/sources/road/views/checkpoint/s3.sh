W=$HOME/Wanderlust-native/work/hw
sh $W/mem.sh slab_off --mode full-road --speed 110 --joins big_sur --shots $W/slab/off --probe 0.42,0.32 --probe-off nepenthe/,MultiMeshInstance3D,big_sur/ | tail -2
sh $W/mem.sh slab_left --mode full-road --speed 110 --joins big_sur --shots $W/slab/left --probe 0.05,0.28 | tail -2
echo S3 DONE
